/**
 * 简历管理页 — HarmonyOS 对齐
 *
 * 对接后端端点:
 *   GET    /v1/resume/list         → 我的简历列表
 *   POST   /v1/resume/upload   → multipart 上传（字段名 file，.txt/.md/.pdf/.docx）
 *   删除与小程序、iOS 一样先不放出来。
 *
 * 按 HARMONY_FRONTEND_ALIGNMENT.md §3.5 规范实现
 */

import { common } from '@kit.AbilityKit';
import { picker } from '@kit.CoreFileKit';
import fs from '@ohos.file.fs';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import type { UploadFileRequest } from '../platform-adapter/platform-types';
import { ResumeApi } from '../shared-core/api/resumeApi';
import type { ResumeListItem, ResumeListResponse, ResumeUploadResult } from '../shared-core/types/resume';
import { Colors, Spacing, Typography } from '../theme';
import { AntiPeepGuard, canUseAntiPeep } from '../security/AntiPeepGuard';
import { Res } from '../common/Res';
import { JobFairConsent } from '../common/JobFairConsent';

@Entry
@Component
struct ResumePage {
  @State resumes: ResumeListItem[] = [];
  @State isLoading: boolean = true;
  @State isLoggedIn: boolean = false;
  @State errorMsg: string = '';
  @State isUploading: boolean = false;
  @State antiPeepSupported: boolean = false;
  @State antiPeepProtected: boolean = false;

  private resumeApi: ResumeApi | null = null;
  private authAdapter: IAuthAdapter | null = null;
  private networkAdapter: INetworkAdapter | null = null;
  private antiPeepGuard: AntiPeepGuard = new AntiPeepGuard();

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.resumeApi = new ResumeApi(adapters.network);
    this.authAdapter = adapters.auth;
    this.networkAdapter = adapters.network;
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
      const guardCtx = this.getUIContext().getHostContext();
      if (guardCtx === undefined) {
        return;
      }
      this.antiPeepGuard.attach(guardCtx, (active: boolean): void => {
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
        this.errorMsg = resp.error?.message || Res.get($r('app.string.resume_load_failed'));
      }
    } catch (_) {
      this.errorMsg = Res.get($r('app.string.resume_network_error'));
    } finally {
      this.isLoading = false;
    }
  }

  // ── 上传 ──

  /**
   * 选择文档 → 拷入沙箱 cache → multipart 上传 /v1/resume/upload → 刷新列表。
   * 支持 .txt/.md 纯文本与 .pdf/.docx 文档（云端 resume-service 解析）；
   * 服务端解析失败返回 convert_failed 时提示换文件重试。
   */
  async pickAndUpload(): Promise<void> {
    if (this.isUploading || !this.resumeApi) {
      return;
    }

    const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;

    // 1. 文档选择器（纯文本 + PDF/DOCX，云端 resume-service 已支持文档解析）
    let uris: Array<string> = [];
    try {
      const docPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(ctx);
      uris = await docPicker.select({
        fileSuffixFilters: ['.txt', '.md', '.pdf', '.docx'],
        maxSelectNumber: 1
      });
    } catch (err) {
      const errMsg: string = (err as Error).message || '';
      if (errMsg.length > 0 && !errMsg.includes('cancel')) {
        this.getUIContext().getPromptAction().showToast({ message: Res.getf($r('app.string.resume_picker_error'), errMsg), duration: 2000 });
      }
      return;
    }
    if (uris.length === 0) {
      return;
    }

    const srcUri: string = uris[0];
    const rawName: string = srcUri.substring(srcUri.lastIndexOf('/') + 1);
    const fileName: string = decodeURIComponent(rawName) || 'resume.txt';
    const destPath: string = `${ctx.cacheDir}/resume_upload_${Date.now()}_${fileName}`;

    this.isUploading = true;
    try {
      // 2. picker URI（file://docs）→ 拷贝到应用沙箱 cache（request.uploadFile 仅支持 internal://cache/）
      const srcFile: fs.File = fs.openSync(srcUri, fs.OpenMode.READ_ONLY);
      try {
        fs.copyFileSync(srcFile.fd, destPath);
      } finally {
        fs.closeSync(srcFile);
      }

      // 3. multipart 上传（internal://cache/ 相对路径）
      const uploadReq: UploadFileRequest = {
        filePath: `internal://cache/${destPath.substring(destPath.lastIndexOf('/') + 1)}`,
        fileName: fileName
      };
      let resp: ApiResponse<ResumeUploadResult> = await this.resumeApi.upload(uploadReq);
      // 新注册用户首次上传返回 403 consent_required：弹窗引导授权 jobseeker_core 后重试一次
      if (!resp.success && resp.error !== undefined && resp.error.code === 'consent_required'
        && this.networkAdapter !== null) {
        const granted: boolean = await JobFairConsent.ensureJobseekerConsent(this.networkAdapter);
        if (granted) {
          resp = await this.resumeApi.upload(uploadReq);
        }
      }
      if (resp.success) {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.resume_upload_success'), duration: 1500 });
        this.isLoading = true;
        await this.loadResumes();
      } else {
        const errCode: string = resp.error?.code || '';
        const errMsg: string = resp.error?.message || Res.get($r('app.string.resume_upload_failed_retry'));
        if (errCode === 'convert_failed') {
          this.getUIContext().getPromptAction().showToast({ message: $r('app.string.resume_txt_only'), duration: 2500 });
        } else {
          this.getUIContext().getPromptAction().showToast({ message: Res.getf($r('app.string.resume_upload_error'), errMsg), duration: 2500 });
        }
      }
    } catch (err) {
      const reason: string = (err as Error).message || Res.get($r('app.string.resume_unknown_error'));
      this.getUIContext().getPromptAction().showToast({ message: Res.getf($r('app.string.resume_upload_error'), reason), duration: 2500 });
    } finally {
      // 4. 清理沙箱临时文件
      try {
        fs.accessSync(destPath);
        fs.unlinkSync(destPath);
      } catch (_) {
        // 临时文件不存在则忽略
      }
      this.isUploading = false;
    }
  }

  // ── 导航 ──

  goBack(): void {
    this.getUIContext().getRouter().back();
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
        Text(this.antiPeepProtected ? $r('app.string.resume_peep_on') : $r('app.string.resume_peep_idle'))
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
      Text($r('app.string.resume_back'))
        .fontSize(15)
        .fontColor($r('app.color.harmony_blue'))
        .onClick(() => { this.goBack(); })

      Blank()

      Text($r('app.string.resume_title'))
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1F2937')

      Blank()

      // 列表非空时的上传入口（空态由 buildEmpty 提供按钮）
      if (this.resumes.length > 0) {
        Text(this.isUploading ? $r('app.string.resume_uploading') : $r('app.string.resume_upload_plus'))
          .fontSize(15)
          .fontColor(this.isUploading ? '#9CA3AF' : $r('app.color.harmony_blue'))
          .onClick(() => {
            this.pickAndUpload();
          })
      } else {
        Row().width(56) // 占位保持居中
      }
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
      Text($r('app.string.resume_loading'))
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
      Text($r('app.string.resume_login_required')).fontSize(16).fontColor('#374151').margin({ top: 10 })
      Text($r('app.string.resume_login_hint')).fontSize(13).fontColor('#9CA3AF').margin({ top: 4 })

      Button($r('app.string.resume_go_login'))
        .fontSize(15)
        .backgroundColor($r('app.color.harmony_blue'))
        .fontColor('#FFFFFF')
        .borderRadius(12)
        .height(44)
        .width(160)
        .margin({ top: 20 })
        .onClick(() => {
          this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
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
      Text($r('app.string.resume_empty')).fontSize(16).fontColor('#374151').margin({ top: 10 })
      Text($r('app.string.resume_empty_hint')).fontSize(13).fontColor('#9CA3AF').margin({ top: 4 })

      Button(this.isUploading ? $r('app.string.resume_uploading') : $r('app.string.resume_btn_upload'))
        .fontSize(15)
        .backgroundColor($r('app.color.harmony_blue'))
        .fontColor('#FFFFFF')
        .borderRadius(12)
        .height(44)
        .width(160)
        .margin({ top: 20 })
        .enabled(!this.isUploading)
        .onClick(() => {
          this.pickAndUpload();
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
          Text(item.title || item.filename || Res.get($r('app.string.resume_unnamed')))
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
