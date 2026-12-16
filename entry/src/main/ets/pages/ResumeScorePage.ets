/**
 * 简历评分&优化结果页（对标 699 分段模式）
 *
 * POST /v1/resume/score     → 评分结果（分值/维度/建议），source: online|attachment
 * POST /v1/resume/improve   → AI 优化建议（strengths/weaknesses/suggestions/summary）
 *
 * 评分/优化分段切换；空简历引导（在线 → 完善在线简历；附件 → 上传附件简历）。
 * 参数：segment: 'score' | 'improve'（默认 score）；source: 'online' | 'attachment'。
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { EmptyState } from '../components/EmptyState';
import { ONLINE_RESUME, RESUME } from '../shared-core/api/endpoints';
import type { ResumeListItem, ResumeListResponse } from '../shared-core/types/resume';

// ── 后端原始响应（宽松可选字段，页面负责归一化） ──

interface ScoreDimRaw {
  name?: string;
  score?: number;
  comment?: string;
}

interface ScoreRespRaw {
  score?: number;
  dimensions?: ScoreDimRaw[];
  suggestions?: string[];
  summary?: string;
  source?: string;
}

interface ImSuggestionRaw {
  area?: string;
  issue?: string;
  advice?: string;
  example?: string;
}

interface ImImprovementsRaw {
  overall_score?: number;
  strengths?: string[];
  weaknesses?: string[];
  suggestions?: ImSuggestionRaw[];
  summary?: string;
}

interface ImRespRaw {
  improvements?: ImImprovementsRaw;
}

interface OnlineBasicsRaw {
  name?: string;
  phone?: string;
  city?: string;
}

interface OnlineWorkRaw {
  company?: string;
  role?: string;
  content?: string;
}

interface OnlineProjRaw {
  name?: string;
  role?: string;
  content?: string;
}

interface OnlineDocRaw {
  basics?: OnlineBasicsRaw;
  summary?: string;
  workExperiences?: OnlineWorkRaw[];
  projectExperiences?: OnlineProjRaw[];
}

interface OnlineRespRaw {
  doc?: OnlineDocRaw | null;
  last_saved_at?: string | null;
}

// ── 请求体 ──

interface ScoreBody {
  source: string;
}

interface ImproveBody {
  resume_text: string;
  focus: string;
}

// ── 页内模型 ──

interface DimRow {
  name: string;
  score: number;
  comment: string;
}

@Entry
@Component
struct ResumeScorePage {
  @State isLoggedIn: boolean = true;
  @State isLoading: boolean = true;
  @State segment: string = 'score';
  @State source: string = 'online';
  @State isEmptyResume: boolean = false;
  // 评分结果
  @State scoreValue: number = 0;
  @State scoreDims: DimRow[] = [];
  @State scoreSuggestions: string[] = [];
  @State scoreSummary: string = '';
  @State scoreLoaded: boolean = false;
  // 优化结果
  @State improveOverall: number = 0;
  @State improveStrengths: string[] = [];
  @State improveWeaknesses: string[] = [];
  @State improveSuggestions: ImSuggestionRaw[] = [];
  @State improveSummary: string = '';
  @State improveLoaded: boolean = false;

  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;

  // ==================== 生命周期 ====================

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
    const params = this.getUIContext().getRouter().getParams() as Record<string, Object>;
    if (params) {
      const seg = params['segment'] as string;
      if (seg === 'improve') {
        this.segment = 'improve';
      }
      const src = params['source'] as string;
      if (src === 'attachment') {
        this.source = 'attachment';
      }
    }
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
    this.loadSegment();
  }

  // ==================== 分段加载 ====================

  loadSegment(): void {
    if (this.segment === 'improve') {
      if (!this.improveLoaded) {
        this.loadImprove();
      } else {
        this.isLoading = false;
      }
    } else {
      if (!this.scoreLoaded) {
        this.loadScore();
      } else {
        this.isLoading = false;
      }
    }
  }

  async loadScore(): Promise<void> {
    if (this.networkAdapter === null) {
      this.isLoading = false;
      return;
    }
    this.isLoading = true;
    this.isEmptyResume = false;
    try {
      const body: ScoreBody = { source: this.source };
      const resp: ApiResponse<ScoreRespRaw> =
        await this.networkAdapter.post<ScoreRespRaw>(ONLINE_RESUME.SCORE, body);
      if (resp.success && resp.data) {
        const dims: DimRow[] = [];
        const rawDims: ScoreDimRaw[] = resp.data.dimensions ? resp.data.dimensions : [];
        for (let i = 0; i < rawDims.length; i++) {
          const d: ScoreDimRaw = rawDims[i];
          dims.push({
            name: d.name ? d.name : '',
            score: d.score ? d.score : 0,
            comment: d.comment ? d.comment : ''
          });
        }
        this.scoreValue = resp.data.score ? resp.data.score : 0;
        this.scoreDims = dims;
        this.scoreSuggestions = resp.data.suggestions ? resp.data.suggestions : [];
        this.scoreSummary = resp.data.summary ? resp.data.summary : '';
        this.scoreLoaded = true;
      } else {
        const errCode: string = resp.error ? resp.error.code : '';
        if (errCode === 'empty_resume') {
          this.isEmptyResume = true;
        }
        this.scoreLoaded = true;
      }
    } catch (e) {
      this.scoreLoaded = true;
    } finally {
      this.isLoading = false;
    }
  }

  async loadImprove(): Promise<void> {
    if (this.networkAdapter === null) {
      this.isLoading = false;
      return;
    }
    this.isLoading = true;
    this.isEmptyResume = false;
    // 优化需要 resume_text：按来源取文本
    const text: string = await this.loadResumeText();
    if (text.trim().length === 0) {
      this.isEmptyResume = true;
      this.isLoading = false;
      this.improveLoaded = true;
      return;
    }
    try {
      const body: ImproveBody = { resume_text: text, focus: 'overall' };
      const resp: ApiResponse<ImRespRaw> =
        await this.networkAdapter.post<ImRespRaw>(RESUME.IMPROVE, body);
      if (resp.success && resp.data && resp.data.improvements) {
        const imp: ImImprovementsRaw = resp.data.improvements;
        this.improveOverall = imp.overall_score ? imp.overall_score : 0;
        this.improveStrengths = imp.strengths ? imp.strengths : [];
        this.improveWeaknesses = imp.weaknesses ? imp.weaknesses : [];
        this.improveSuggestions = imp.suggestions ? imp.suggestions : [];
        this.improveSummary = imp.summary ? imp.summary : '';
        this.improveLoaded = true;
      } else {
        this.improveLoaded = true;
      }
    } catch (e) {
      this.improveLoaded = true;
    } finally {
      this.isLoading = false;
    }
  }

  /** 按来源拼装 resume_text（评分由服务端拼装；优化需前端传文本） */
  private async loadResumeText(): Promise<string> {
    if (this.networkAdapter === null) {
      return '';
    }
    if (this.source === 'attachment') {
      try {
        const resp: ApiResponse<ResumeListResponse> =
          await this.networkAdapter.get<ResumeListResponse>(RESUME.LIST);
        if (resp.success && resp.data && resp.data.resumes && resp.data.resumes.length > 0) {
          const item: ResumeListItem = resp.data.resumes[0];
          const extracted = item.extracted;
          if (extracted) {
            const parts: string[] = [];
            if (extracted.summary && extracted.summary.length > 0) {
              parts.push(extracted.summary);
            }
            if (extracted.skills && extracted.skills.length > 0) {
              parts.push(extracted.skills.join('、'));
            }
            if (extracted.experiences) {
              for (let i = 0; i < extracted.experiences.length; i++) {
                const exp = extracted.experiences[i];
                parts.push((exp.company ? exp.company : '') + ' ' +
                  (exp.title ? exp.title : '') + ' ' + (exp.description ? exp.description : ''));
              }
            }
            const joined: string = parts.join('\n');
            return joined;
          }
        }
      } catch (e) {
        return '';
      }
      return '';
    }
    // 在线简历
    try {
      const resp: ApiResponse<OnlineRespRaw> =
        await this.networkAdapter.get<OnlineRespRaw>(ONLINE_RESUME.GET);
      if (resp.success && resp.data && resp.data.doc) {
        const doc: OnlineDocRaw = resp.data.doc;
        const lines: string[] = [];
        const basics: OnlineBasicsRaw | undefined = doc.basics;
        if (basics && basics.name) {
          lines.push(basics.name);
        }
        if (doc.summary && doc.summary.length > 0) {
          lines.push(doc.summary);
        }
        const works: OnlineWorkRaw[] = doc.workExperiences ? doc.workExperiences : [];
        for (let i = 0; i < works.length; i++) {
          const w: OnlineWorkRaw = works[i];
          lines.push((w.company ? w.company : '') + ' ' + (w.role ? w.role : '') +
            ' ' + (w.content ? w.content : ''));
        }
        const projs: OnlineProjRaw[] = doc.projectExperiences ? doc.projectExperiences : [];
        for (let i = 0; i < projs.length; i++) {
          const p: OnlineProjRaw = projs[i];
          lines.push((p.name ? p.name : '') + ' ' + (p.role ? p.role : '') +
            ' ' + (p.content ? p.content : ''));
        }
        return lines.join('\n');
      }
    } catch (e) {
      return '';
    }
    return '';
  }

  // ==================== 分段切换 ====================

  switchSegment(seg: string): void {
    if (this.segment === seg) {
      return;
    }
    this.segment = seg;
    this.loadSegment();
  }

  // ==================== 导航 ====================

  goBack(): void {
    this.getUIContext().getRouter().back();
  }

  goLogin(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
  }

  /** 空简历引导：在线 → 完善在线简历；附件 → 上传附件简历 */
  goFillResume(): void {
    if (this.source === 'attachment') {
      this.getUIContext().getRouter().pushUrl({ url: 'pages/AttachmentResumePage' });
    } else {
      this.getUIContext().getRouter().pushUrl({ url: 'pages/OnlineResumePage' });
    }
  }

  // ==================== 构建 ====================

  build() {
    Column() {
      // ── 顶部标题：简历评分 ──
      Row() {
        Text('‹')
          .fontSize(26)
          .fontColor(Colors.TextPrimary)
          .onClick(() => {
            this.goBack();
          })
        Text($r('app.string.jf_score_title'))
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
        Column() {
          EmptyState({
            iconText: '📄',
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
      } else {
        // ── 评分 / 优化 分段切换 ──
        Row() {
          Text($r('app.string.jf_tab_score'))
            .fontSize(Typography.FontBody)
            .fontWeight(this.segment === 'score' ? Typography.WeightBold : Typography.WeightNormal)
            .fontColor(this.segment === 'score' ? Colors.TextInverse : Colors.TextSecondary)
            .backgroundColor(this.segment === 'score' ? Colors.HarmonyBlue : Colors.BgCard)
            .borderRadius(Spacing.RadiusCapsule)
            .layoutWeight(1)
            .height(40)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.switchSegment('score');
            })
          Text($r('app.string.jf_tab_optimize'))
            .fontSize(Typography.FontBody)
            .fontWeight(this.segment === 'improve' ? Typography.WeightBold : Typography.WeightNormal)
            .fontColor(this.segment === 'improve' ? Colors.TextInverse : Colors.TextSecondary)
            .backgroundColor(this.segment === 'improve' ? Colors.HarmonyBlue : Colors.BgCard)
            .borderRadius(Spacing.RadiusCapsule)
            .layoutWeight(1)
            .height(40)
            .textAlign(TextAlign.Center)
            .margin({ left: Spacing.SpaceSM })
            .onClick(() => {
              this.switchSegment('improve');
            })
        }
        .width('100%')
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, bottom: Spacing.SpaceSM })

        if (this.isLoading) {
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
        } else if (this.isEmptyResume) {
          // ── 空简历引导 ──
          Column() {
            EmptyState({
              iconText: '📄',
              titleText: Res.get($r('app.string.jf_score_empty_guide')),
              actionLabel: this.source === 'attachment' ? Res.get($r('app.string.jf_upload_resume'))
                : Res.get($r('app.string.jf_improve_online')),
              onAction: () => {
                this.goFillResume();
              }
            })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else if (this.segment === 'score') {
          this.buildScoreResult()
        } else {
          this.buildImproveResult()
        }
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  // ── 评分结果 ──
  @Builder
  buildScoreResult() {
    Scroll() {
      Column() {
        // 分值卡：综合评分
        Column() {
          Text($r('app.string.jf_score_result'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
          Text(this.scoreValue.toString())
            .fontSize(56)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.HarmonyBlue)
            .margin({ top: Spacing.SpaceXS })
          if (this.scoreSummary.length > 0) {
            Text(this.scoreSummary)
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextSecondary)
              .textAlign(TextAlign.Center)
              .margin({ top: Spacing.SpaceSM })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding({ top: Spacing.SpaceLG, bottom: Spacing.SpaceLG })
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusLG)

        // 评分维度
        Column() {
          Text($r('app.string.jf_score_dims'))
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .width('100%')
          ForEach(this.scoreDims, (dim: DimRow) => {
            Column() {
              Row() {
                Text(dim.name)
                  .fontSize(Typography.FontBody)
                  .fontColor(Colors.TextPrimary)
                  .layoutWeight(1)
                Text(dim.score.toString())
                  .fontSize(Typography.FontBody)
                  .fontWeight(Typography.WeightMedium)
                  .fontColor(Colors.HarmonyBlue)
              }
              .width('100%')
              Progress({ value: dim.score, total: 100, type: ProgressType.Linear })
                .width('100%')
                .height(6)
                .color(Colors.HarmonyBlue)
                .backgroundColor(Colors.BgPage)
                .borderRadius(3)
                .margin({ top: Spacing.SpaceXS })
              if (dim.comment.length > 0) {
                Text(dim.comment)
                  .fontSize(Typography.FontCaption)
                  .fontColor(Colors.TextTertiary)
                  .width('100%')
                  .margin({ top: Spacing.SpaceXS })
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .margin({ top: Spacing.SpaceMD })
          }, (dim: DimRow) => dim.name + dim.score.toString())
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding(Spacing.SpaceMD)
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusLG)
        .margin({ top: Spacing.SpaceMD })

        // 优化建议
        if (this.scoreSuggestions.length > 0) {
          Column() {
            Text($r('app.string.jf_score_suggestions'))
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
              .width('100%')
            ForEach(this.scoreSuggestions, (s: string, index: number) => {
              Text((index + 1).toString() + '. ' + s)
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.TextSecondary)
                .width('100%')
                .margin({ top: Spacing.SpaceSM })
            }, (s: string, index: number) => index.toString() + s)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(Spacing.SpaceMD)
          .backgroundColor(Colors.BgCard)
          .borderRadius(Spacing.RadiusLG)
          .margin({ top: Spacing.SpaceMD })
        }
      }
      .width('100%')
      .padding({
        left: Spacing.SpaceMD,
        right: Spacing.SpaceMD,
        top: Spacing.SpaceSM,
        bottom: Spacing.SpaceXL
      })
    }
    .width('100%')
    .layoutWeight(1)
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  // ── 优化结果 ──
  @Builder
  buildImproveResult() {
    Scroll() {
      Column() {
        // 综合分
        Column() {
          Text($r('app.string.jf_optimize_result'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
          if (this.improveOverall > 0) {
            Text(this.improveOverall.toString())
              .fontSize(48)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.HarmonyBlue)
              .margin({ top: Spacing.SpaceXS })
          }
          if (this.improveSummary.length > 0) {
            Text(this.improveSummary)
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextSecondary)
              .textAlign(TextAlign.Center)
              .margin({ top: Spacing.SpaceSM })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding({ top: Spacing.SpaceLG, bottom: Spacing.SpaceLG })
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusLG)

        // 优势 / 不足
        if (this.improveStrengths.length > 0 || this.improveWeaknesses.length > 0) {
          Column() {
            ForEach(this.improveStrengths, (s: string, index: number) => {
              Text('✓ ' + s)
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.TextSecondary)
                .width('100%')
                .margin({ top: Spacing.SpaceXS })
            }, (s: string, index: number) => 's' + index.toString() + s)
            ForEach(this.improveWeaknesses, (s: string, index: number) => {
              Text('! ' + s)
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.TextTertiary)
                .width('100%')
                .margin({ top: Spacing.SpaceXS })
            }, (s: string, index: number) => 'w' + index.toString() + s)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(Spacing.SpaceMD)
          .backgroundColor(Colors.BgCard)
          .borderRadius(Spacing.RadiusLG)
          .margin({ top: Spacing.SpaceMD })
        }

        // 优化建议（area / issue / advice）
        if (this.improveSuggestions.length > 0) {
          Column() {
            Text($r('app.string.jf_score_suggestions'))
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
              .width('100%')
            ForEach(this.improveSuggestions, (sug: ImSuggestionRaw, index: number) => {
              Column() {
                Text((sug.area ? sug.area : '') + (sug.issue ? '：' + sug.issue : ''))
                  .fontSize(Typography.FontBody)
                  .fontWeight(Typography.WeightMedium)
                  .fontColor(Colors.TextPrimary)
                  .width('100%')
                if (sug.advice && sug.advice.length > 0) {
                  Text(sug.advice)
                    .fontSize(Typography.FontCaption)
                    .fontColor(Colors.TextSecondary)
                    .width('100%')
                    .margin({ top: Spacing.SpaceXS })
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
              .margin({ top: Spacing.SpaceMD })
            }, (sug: ImSuggestionRaw, index: number) => index.toString() + (sug.area ? sug.area : ''))
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(Spacing.SpaceMD)
          .backgroundColor(Colors.BgCard)
          .borderRadius(Spacing.RadiusLG)
          .margin({ top: Spacing.SpaceMD })
        }
      }
      .width('100%')
      .padding({
        left: Spacing.SpaceMD,
        right: Spacing.SpaceMD,
        top: Spacing.SpaceSM,
        bottom: Spacing.SpaceXL
      })
    }
    .width('100%')
    .layoutWeight(1)
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }
}
