/**
 * 附件简历管理页（对标 698）
 *
 * GET    /v1/resume/list           → 附件列表（解析状态由 extracted 派生）
 * POST   /v1/resume/upload         → multipart 上传（PDF/DOCX，类型与大小校验）
 * DELETE /v1/resume/:resume_id     → 删除（二次确认）
 *
 * 空状态：回形针图标 + 「还没有附件简历」+ 格式说明；
 * 底部：「上传简历」（浅色）+「完善在线简历」（蓝色）。
 */

import { common } from '@kit.AbilityKit';
import { picker } from '@kit.CoreFileKit';
import fs from '@ohos.file.fs';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import type { UploadFileRequest } from '../platform-adapter/platform-types';
import { ResumeApi } from '../shared-core/api/resumeApi';
import type { ResumeListItem, ResumeListResponse, ResumeUploadResult, ResumeDeleteResponse } from '../shared-core/types/resume';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { EmptyState } from '../components/EmptyState';
import { JobFairConsent } from '../common/JobFairConsent';

/** 客户端上传大小上限：20MB */
const MAX_UPLOAD_BYTES: number = 20 * 1024 * 1024;

/** 允许的附件扩展名（与后端 allowed 对齐中取 PDF/DOCX 子集，SC 对标 698） */
const ALLOWED_SUFFIXES: string[] = ['.pdf', '.docx'];

@Entry
@Component
struct AttachmentResumePage {
  @State isLoggedIn: boolean = true;
  @State isLoading: boolean = true;
  @State isUploading: boolean = false;
  @State errorMsg: string = '';
  @State resumes: ResumeListItem[] = [];

  private resumeApi: ResumeApi | null = null;
  private authAdapter: IAuthAdapter | null = null;
  private networkAdapter: INetworkAdapter | null = null;

  // ==================== 生命周期 ====================

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.resumeApi = new ResumeApi(adapters.network);
    this.authAdapter = adapters.auth;
    this.networkAdapter = adapters.network;
  }

  onPageShow(): void {
    this.refresh();
  }

  async refresh(): Promise<void> {
    if (this.authAdapter) {
      try {
        this.isLoggedIn = await this.authAdapter.isLoggedIn();
      } catch (e) {
        this.isLoggedIn = false;
      }
    }
    if (!this.isLoggedIn) {
      this.isLoading = false;
      return;
    }
    this.loadList();
  }

  // ==================== 数据加载 ====================

  async loadList(): Promise<void> {
    if (this.resumeApi === null) {
      this.errorMsg = Res.get($r('app.string.jf_load_fail'));
      this.isLoading = false;
      return;
    }
    this.isLoading = true;
    this.errorMsg = '';
    try {
      const resp: ApiResponse<ResumeListResponse> = await this.resumeApi.list();
      if (resp.success && resp.data) {
        const list: ResumeListItem[] = resp.data.resumes ? resp.data.resumes : [];
        this.resumes = list;
      } else {
        this.errorMsg = resp.error ? resp.error.message : Res.get($r('app.string.jf_load_fail'));
      }
    } catch (e) {
      this.errorMsg = Res.get($r('app.string.jf_load_fail'));
    } finally {
      this.isLoading = false;
    }
  }

  // ==================== 上传（复用 /v1/resume/upload） ====================

  /**
   * 选择 PDF/DOCX → 类型/大小校验 → 拷入沙箱 cache → multipart 上传。
   * replaceId 非空表示「替换」语义：上传成功后删除旧附件。
   */
  async pickAndUpload(replaceId: string): Promise<void> {
    if (this.isUploading || this.resumeApi === null) {
      return;
    }
    const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;

    // 1. 文档选择器（仅 PDF / DOCX）
    let uris: string[] = [];
    try {
      const docPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(ctx);
      uris = await docPicker.select({
        fileSuffixFilters: ALLOWED_SUFFIXES,
        maxSelectNumber: 1
      });
    } catch (err) {
      const errMsg: string = (err as Error).message ? (err as Error).message : '';
      if (errMsg.length > 0 && !errMsg.includes('cancel')) {
        this.getUIContext().getPromptAction().showToast({ message: errMsg, duration: 2000 });
      }
      return;
    }
    if (uris.length === 0) {
      return;
    }

    const srcUri: string = uris[0];
    const rawName: string = srcUri.substring(srcUri.lastIndexOf('/') + 1);
    const fileName: string = decodeURIComponent(rawName) ? decodeURIComponent(rawName) : 'resume.pdf';

    // 2. 类型校验（双保险：选择器过滤 + 扩展名复核）
    const lowerName: string = fileName.toLowerCase();
    let suffixOk: boolean = false;
    for (let i = 0; i < ALLOWED_SUFFIXES.length; i++) {
      if (lowerName.endsWith(ALLOWED_SUFFIXES[i])) {
        suffixOk = true;
        break;
      }
    }
    if (!suffixOk) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_file_type_invalid')), duration: 2500 });
      return;
    }

    const destPath: string = `${ctx.cacheDir}/resume_upload_${Date.now()}_${fileName}`;
    this.isUploading = true;
    try {
      // 3. picker URI → 拷贝到应用沙箱 cache（request.uploadFile 仅支持 internal://cache/）
      const srcFile: fs.File = fs.openSync(srcUri, fs.OpenMode.READ_ONLY);
      try {
        fs.copyFileSync(srcFile.fd, destPath);
      } finally {
        fs.closeSync(srcFile);
      }

      // 4. 大小校验（≤ 20MB）
      const stat: fs.Stat = fs.statSync(destPath);
      if (stat.size > MAX_UPLOAD_BYTES) {
        this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_file_too_large')), duration: 2500 });
        return;
      }

      // 5. multipart 上传
      const uploadReq: UploadFileRequest = {
        filePath: `internal://cache/${destPath.substring(destPath.lastIndexOf('/') + 1)}`,
        fileName: fileName
      };
      let resp: ApiResponse<ResumeUploadResult> = await this.resumeApi.upload(uploadReq);
      // 首次使用返回 403 consent_required：弹窗引导授权 jobseeker_core 后重试一次
      if (!resp.success && resp.error !== undefined && resp.error.code === 'consent_required'
        && this.networkAdapter !== null) {
        const granted: boolean = await JobFairConsent.ensureJobseekerConsent(this.networkAdapter);
        if (granted) {
          resp = await this.resumeApi.upload(uploadReq);
        }
      }
      if (resp.success) {
        // 替换语义：新附件上传成功后删除旧附件
        if (replaceId.length > 0) {
          await this.deleteSilently(replaceId);
        }
        this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_upload_ok')), duration: 1500 });
        await this.loadList();
      } else {
        const errCode: string = resp.error ? resp.error.code : '';
        const errMsg: string = resp.error ? resp.error.message : '';
        if (errCode === 'convert_failed' || errCode === 'bad_request') {
          this.getUIContext().getPromptAction().showToast({ message: errMsg.length > 0 ? errMsg : Res.get($r('app.string.jf_file_type_invalid')), duration: 2500 });
        } else {
          this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_upload_fail')), duration: 2500 });
        }
      }
    } catch (err) {
      const reason: string = (err as Error).message ? (err as Error).message : '';
      this.getUIContext().getPromptAction().showToast({
        message: reason.length > 0 ? reason : Res.get($r('app.string.jf_upload_fail')),
        duration: 2500
      });
    } finally {
      // 6. 清理沙箱临时文件
      try {
        fs.accessSync(destPath);
        fs.unlinkSync(destPath);
      } catch (e) {
        // 临时文件不存在则忽略
      }
      this.isUploading = false;
    }
  }

  /** 静默删除（替换流程内部使用，不弹确认） */
  private async deleteSilently(resumeId: string): Promise<void> {
    if (this.resumeApi === null) {
      return;
    }
    try {
      await this.resumeApi.delete(resumeId);
    } catch (e) {
      // 替换场景删除失败不阻断主流程，保留旧附件
    }
  }

  // ==================== 删除（二次确认） ====================

  confirmDelete(item: ResumeListItem): void {
    this.getUIContext().showAlertDialog({
      title: Res.get($r('app.string.jf_attachment_title')),
      message: Res.get($r('app.string.jf_attachment_delete_confirm')),
      primaryButton: {
        value: Res.get($r('app.string.jf_btn_cancel')),
        action: (): void => {
        }
      },
      secondaryButton: {
        value: Res.get($r('app.string.jf_btn_confirm')),
        action: (): void => {
          this.deleteItem(item.id);
        }
      }
    });
  }

  async deleteItem(resumeId: string): Promise<void> {
    if (this.resumeApi === null) {
      return;
    }
    try {
      const resp: ApiResponse<ResumeDeleteResponse> = await this.resumeApi.delete(resumeId);
      if (resp.success) {
        this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_attachment_deleted')), duration: 1500 });
      } else {
        this.getUIContext().getPromptAction().showToast({
          message: resp.error ? resp.error.message : Res.get($r('app.string.jf_load_fail')),
          duration: 2000
        });
      }
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_load_fail')), duration: 2000 });
    } finally {
      await this.loadList();
    }
  }

  // ==================== 查看解析结果 ====================

  viewItem(item: ResumeListItem): void {
    const extracted = item.extracted;
    if (extracted && extracted.summary && extracted.summary.length > 0) {
      this.getUIContext().showAlertDialog({
        title: item.title ? item.title : item.filename,
        message: extracted.summary,
        primaryButton: {
          value: Res.get($r('app.string.jf_btn_confirm')),
          action: (): void => {
          }
        }
      });
    } else {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_parse_pending')), duration: 2000 });
    }
  }

  // ==================== 状态派生 ====================

  /** 解析状态：extracted 有摘要/技能 → 已解析；否则解析中 */
  private parseStatusOf(item: ResumeListItem): string {
    const extracted = item.extracted;
    if (extracted && ((extracted.summary && extracted.summary.length > 0) ||
      (extracted.skills && extracted.skills.length > 0))) {
      return Res.get($r('app.string.jf_parse_done'));
    }
    return Res.get($r('app.string.jf_parse_pending'));
  }

  private formatFileSize(bytes: number): string {
    const size: number = bytes ? bytes : 0;
    if (size < 1024) {
      return size.toString() + ' B';
    }
    if (size < 1024 * 1024) {
      return (size / 1024).toFixed(1) + ' KB';
    }
    return (size / (1024 * 1024)).toFixed(1) + ' MB';
  }

  private formatDate(dateStr: string): string {
    if (!dateStr) {
      return '';
    }
    try {
      const d: Date = new Date(dateStr);
      const m: number = d.getMonth() + 1;
      const day: number = d.getDate();
      return `${d.getFullYear()}-${m.toString().padStart(2, '0')}-${day.toString().padStart(2, '0')}`;
    } catch (e) {
      return dateStr.length > 10 ? dateStr.substring(0, 10) : dateStr;
    }
  }

  // ==================== 导航 ====================

  goBack(): void {
    this.getUIContext().getRouter().back();
  }

  goLogin(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
  }

  goOnlineResume(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/OnlineResumePage' });
  }

  // ==================== 构建 ====================

  build() {
    Column() {
      // ── 顶部标题：附件简历 ──
      Row() {
        Text('‹')
          .fontSize(26)
          .fontColor(Colors.TextPrimary)
          .onClick(() => {
            this.goBack();
          })
        Text($r('app.string.jf_attachment_title'))
          .fontSize(Typography.FontHeading)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(' ')
          .fontSize(26)
          .visibility(Visibility.None)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({
        left: Spacing.SpaceML,
        right: Spacing.SpaceML,
        top: Spacing.SpaceMS,
        bottom: Spacing.SpaceSM
      })

      if (!this.isLoggedIn) {
        // ── 未登录：引导登录 ──
        Column() {
          EmptyState({
            iconText: '📎',
            titleText: Res.get($r('app.string.resume_login_required')),
            descText: Res.get($r('app.string.resume_login_hint')),
            actionLabel: Res.get($r('app.string.resume_go_login')),
            onAction: () => {
              this.goLogin();
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.isLoading) {
        Column() {
          LoadingProgress()
            .width(40)
            .height(40)
            .color(Colors.HarmonyBlue)
          Text($r('app.string.home_loading'))
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceMS })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.errorMsg.length > 0) {
        Column() {
          EmptyState({
            iconText: '⚠️',
            titleText: this.errorMsg,
            actionLabel: Res.get($r('app.string.jf_btn_retry')),
            onAction: () => {
              this.loadList();
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        // ── 主体：列表 / 空状态 ──
        Scroll() {
          Column() {
            if (this.resumes.length === 0) {
              // 空状态：回形针 + 还没有附件简历 + 格式说明
              Column() {
                Column() {
                  Text('📎')
                    .fontSize(56)
                  Text($r('app.string.jf_attachment_empty'))
                    .fontSize(Typography.FontTitle)
                    .fontWeight(Typography.WeightMedium)
                    .fontColor(Colors.TextPrimary)
                    .margin({ top: Spacing.SpaceMD })
                  Text($r('app.string.jf_attachment_empty_desc'))
                    .fontSize(Typography.FontCaption)
                    .fontColor(Colors.TextTertiary)
                    .textAlign(TextAlign.Center)
                    .margin({ top: Spacing.SpaceXS })
                }
                .width('100%')
                .padding({ left: Spacing.SpaceXL, right: Spacing.SpaceXL, top: Spacing.Space3XL, bottom: Spacing.Space3XL })
                .alignItems(HorizontalAlign.Center)
                .border({
                  width: 1,
                  color: Colors.BorderLight,
                  style: BorderStyle.Dashed
                })
                .borderRadius(Spacing.RadiusLG)
                .margin({ top: Spacing.SpaceSM })
              }
              .width('100%')
            } else {
              ForEach(this.resumes, (item: ResumeListItem) => {
                this.buildAttachmentCard(item)
              }, (item: ResumeListItem) => item.id)
            }
          }
          .width('100%')
          .padding({
            left: Spacing.SpaceMD,
            right: Spacing.SpaceMD,
            top: Spacing.SpaceSM,
            bottom: Spacing.SpaceLG
          })
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)

        // ── 底部操作栏：上传简历 / 完善在线简历 ──
        Column({ space: Spacing.SpaceSM }) {
          Text(this.isUploading ? Res.get($r('app.string.home_loading')) : Res.get($r('app.string.jf_upload_resume')))
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightMedium)
            .fontColor(Colors.TextPrimary)
            .backgroundColor(Colors.BgCard)
            .borderRadius(Spacing.RadiusCapsule)
            .border({ width: 1, color: Colors.BorderLight })
            .height(Spacing.ButtonHeight)
            .width('100%')
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.pickAndUpload('');
            })

          Text($r('app.string.jf_improve_online'))
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightMedium)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.HarmonyBlue)
            .borderRadius(Spacing.RadiusCapsule)
            .height(Spacing.ButtonHeight)
            .width('100%')
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.goOnlineResume();
            })
        }
        .width('100%')
        .padding({
          left: Spacing.SpaceMD,
          right: Spacing.SpaceMD,
          top: Spacing.SpaceSM,
          bottom: Spacing.SpaceMD
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  // ── 附件卡片 ──
  @Builder
  buildAttachmentCard(item: ResumeListItem) {
    Column() {
      Row() {
        Column() {
          Text('📄')
            .fontSize(28)
        }
        .width(48)
        .height(48)
        .borderRadius(Spacing.RadiusMD)
        .backgroundColor(Colors.TagBlueBg)
        .justifyContent(FlexAlign.Center)

        Column() {
          Text(item.title ? item.title : item.filename)
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightMedium)
            .fontColor(Colors.TextPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.formatFileSize(item.file_size ? item.file_size : 0) + ' · ' + this.formatDate(item.uploaded_at))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceXS })
          Text(Res.getf($r('app.string.jf_parse_status'), this.parseStatusOf(item)))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
            .margin({ top: Spacing.SpaceXS })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: Spacing.SpaceMD })
      }
      .width('100%')

      // 操作行：查看 / 替换 / 删除
      Row({ space: Spacing.SpaceLG }) {
        Text($r('app.string.jf_view_file'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.HarmonyBlue)
          .onClick(() => {
            this.viewItem(item);
          })
        Text($r('app.string.jf_btn_replace'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.HarmonyBlue)
          .onClick(() => {
            this.pickAndUpload(item.id);
          })
        Text($r('app.string.jf_remove_entry'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .onClick(() => {
            this.confirmDelete(item);
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .margin({ top: Spacing.SpaceSM })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Spacing.SpaceMD)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
    .margin({ bottom: Spacing.SpaceMS })
  }
}
