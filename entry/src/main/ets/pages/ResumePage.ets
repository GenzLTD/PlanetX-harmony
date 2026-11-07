/**
 * 简历管理页 — HarmonyOS 对齐
 *
 * 对接后端端点:
 *   GET    /v1/resume/list         → 我的简历列表
 *   删除与小程序、iOS 一样先不放出来。
 *
 * 按 HARMONY_FRONTEND_ALIGNMENT.md §3.5 规范实现
 */
import { promptAction, router } from '@kit.ArkUI';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { ResumeApi } from '../shared-core/api/resumeApi';
import type { ResumeListItem, ResumeListResponse } from '../shared-core/types/resume';
import { Colors, Spacing, Typography } from '../theme';
import { AntiPeepGuard, canUseAntiPeep } from '../security/AntiPeepGuard';

@Entry
@Component
struct ResumePage {
  @State resumes: ResumeListItem[] = [];
  @State isLoading: boolean = true;
  @State isLoggedIn: boolean = false;
  @State errorMsg: string = '';
  @State antiPeepSupported: boolean = false;
  @State antiPeepProtected: boolean = false;

  private resumeApi: ResumeApi | null = null;
  private authAdapter: IAuthAdapter | null = null;
  private antiPeepGuard: AntiPeepGuard = new AntiPeepGuard();

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.resumeApi = new ResumeApi(adapters.network);
    this.authAdapter = adapters.auth;
    this.attachAntiPeepGuard();
    this.init();
  }

  aboutToDisappear(): void {
    this.antiPeepGuard.detach();
  }

  // 简历属敏感信息：挂载系统防窥守卫，检测到他人注视时为主窗口加遮罩
  attachAntiPeepGuard(): void {
    this.antiPeepSupported = canUseAntiPeep();
    if (this.antiPeepSupported) {
      this.antiPeepGuard.attach(getContext(this), (active: boolean): void => {
        this.antiPeepProtected = active;
      });
    }
  }

  async init(): Promise<void> {
    this.isLoading = true;
    this.errorMsg = '';

    // 检查登录状态
    if (this.authAdapter) {
      try {
        this.isLoggedIn = await this.authAdapter.isLoggedIn();
      } catch (_) {
        this.isLoggedIn = false;
      }
    }

    if (!this.isLoggedIn) {
      this.isLoading = false;
      return;
    }

    await this.loadResumes();
  }

  async loadResumes(): Promise<void> {
    if (!this.resumeApi) {
      this.isLoading = false;
      return;
    }

    try {
      const resp: ApiResponse<ResumeListResponse> = await this.resumeApi.list();
      if (resp.success && resp.data) {
        this.resumes = resp.data.resumes || [];
      } else {
        this.errorMsg = resp.error?.message || '加载失败';
      }
    } catch (_) {
      this.errorMsg = '网络错误，请重试';
    } finally {
      this.isLoading = false;
    }
  }

  // ── 导航 ──

  goBack(): void {
    router.back();
  }

  // ── 格式化 ──

  formatFileSize(bytes: number): string {
    if (!bytes) { return '0 B'; }
    if (bytes < 1024) { return bytes + ' B'; }
    if (bytes < 1024 * 1024) { return (bytes / 1024).toFixed(1) + ' KB'; }
    return (bytes / (1024 * 1024)).toFixed(1) + ' MB';
  }

  formatDate(dateStr: string): string {
    if (!dateStr) { return ''; }
    try {
      const d = new Date(dateStr);
      const m = d.getMonth() + 1;
      const day = d.getDate();
      return `${d.getFullYear()}-${m.toString().padStart(2, '0')}-${day.toString().padStart(2, '0')}`;
    } catch (_) {
      return dateStr.slice(0, 10);
    }
  }

  // ── 构建 ──

  build() {
    Column() {
      // 顶部导航
      this.buildHeader();

      // 防窥状态指示
      this.buildPrivacyBanner();

      // 内容区
      if (this.isLoading) {
        this.buildLoading();
      } else if (!this.isLoggedIn) {
        this.buildLoginPrompt();
      } else if (this.resumes.length === 0) {
        this.buildEmpty();
      } else {
        this.buildResumeList();
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F3F4F6')
  }

  @Builder
  buildPrivacyBanner() {
    if (this.antiPeepSupported) {
      Row() {
        Text(this.antiPeepProtected ? '🔒 防窥保护已开启' : '🛡 防窥保护待命中')
          .fontSize(11)
          .fontColor(this.antiPeepProtected ? '#22C55E' : '#9CA3AF')
      }
      .width('100%')
      .padding({ top: 6, bottom: 6 })
      .justifyContent(FlexAlign.Center)
      .backgroundColor('#FFFFFF')
    }
  }

  @Builder
  buildHeader() {
    Row() {
      Text('← 返回')
        .fontSize(15)
        .fontColor($r('app.color.harmony_blue'))
        .onClick(() => { this.goBack(); })

      Blank()

      Text('我的简历')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1F2937')

      Blank()

      Row().width(56) // 占位保持居中
    }
    .width('100%')
    .height(48)
    .padding({ left: 16, right: 16 })
    .backgroundColor('#FFFFFF')
  }

  @Builder
  buildLoading() {
    Column() {
      LoadingProgress()
        .width(40)
        .height(40)
        .color($r('app.color.harmony_blue'))
      Text('加载简历列表...')
        .fontSize(14)
        .fontColor('#9CA3AF')
        .margin({ top: 12 })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  buildLoginPrompt() {
    Column() {
      Text('📄').fontSize(56)
      Text('请先登录').fontSize(16).fontColor('#374151').margin({ top: 10 })
      Text('登录后可管理你的简历').fontSize(13).fontColor('#9CA3AF').margin({ top: 4 })

      Button('去登录')
        .fontSize(15)
        .backgroundColor($r('app.color.harmony_blue'))
        .fontColor('#FFFFFF')
        .borderRadius(12)
        .height(44)
        .width(160)
        .margin({ top: 20 })
        .onClick(() => {
          router.pushUrl({ url: 'pages/LoginPage' });
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  buildEmpty() {
    Column() {
      Text('📄').fontSize(56)
      Text('暂无简历').fontSize(16).fontColor('#374151').margin({ top: 10 })
      Text('上传你的第一份简历开始求职').fontSize(13).fontColor('#9CA3AF').margin({ top: 4 })

      Button('上传简历')
        .fontSize(15)
        .backgroundColor($r('app.color.harmony_blue'))
        .fontColor('#FFFFFF')
        .borderRadius(12)
        .height(44)
        .width(160)
        .margin({ top: 20 })
        .onClick(() => {
          promptAction.showToast({ message: '上传功能建设中，敬请期待', duration: 1500 });
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  buildResumeList() {
    List() {
      ForEach(this.resumes, (item: ResumeListItem, index: number) => {
        ListItem() {
          this.buildResumeCard(item, index);
        }
        .margin({ bottom: 12 })
      })
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: 16, right: 16, top: 12 })
    .scrollBar(BarState.Off)
  }

  @Builder
  buildResumeCard(item: ResumeListItem, index: number) {
    Column() {
      Row() {
        // 图标
        Column() {
          Text('📄')
            .fontSize(28)
        }
        .width(48)
        .height(48)
        .borderRadius(12)
        .backgroundColor('#EEF2FF')
        .justifyContent(FlexAlign.Center)

        // 信息
        Column() {
          Text(item.title || item.filename || '未命名简历')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor('#1F2937')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Row() {
            Text(this.formatFileSize(item.file_size ?? 0))
              .fontSize(12)
              .fontColor('#9CA3AF')

            Text(' · ')
              .fontSize(12)
              .fontColor('#9CA3AF')

            Text(this.formatDate(item.uploaded_at))
              .fontSize(12)
              .fontColor('#9CA3AF')
          }
          .margin({ top: 4 })

          // 提取信息预览
          if (item.extracted && item.extracted.summary) {
            Text(item.extracted.summary)
              .fontSize(13)
              .fontColor('#6B7280')
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 8 })
          }

          // 技能标签
          if (item.extracted && item.extracted.skills && item.extracted.skills.length > 0) {
            Row() {
              ForEach(item.extracted.skills.slice(0, 5), (skill: string) => {
                Text(skill)
                  .fontSize(11)
                  .fontColor($r('app.color.harmony_blue'))
                  .backgroundColor('#EEF2FF')
                  .borderRadius(4)
                  .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                  .margin({ right: 6 })
              })
            }
            .margin({ top: 8 })
            .width('100%')
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: 12 })
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(14)
  }
}
