/**
 * JD 智能匹配页 — 成长对标机制（从粘贴 JD 开始）
 *
 * 对接后端端点:
 *   POST /v1/jobs/parse        → JD 原文 → 结构化职位（回显确认目标岗位）
 *   POST /v1/jobs/jd-match     → { jd_text, resume_id } → 适配度分析
 *                                （服务端按 resume_id 校验归属后取 PG 简历全文，
 *                                  未脱敏文本只打本机 Ollama，结果落库 doc_type='jd_match'）
 *   POST /v1/jobs/jd-deep-match → { match_id, company_name, resident_city, resident_district }
 *                                → 「钱多事少离家近」深度匹配：QCC（企查查）MCP 企业数据
 *                                  + JD 薪资 + 用户常驻定位三维打分，结果追加写回 PG
 *
 * 常驻定位：LocationKit 权限申请 → getCurrentLocation → 逆地理编码取城市/区；
 * 任一环节不可用（权限拒绝/开关关闭/编码服务不可用）降级为手动输入常驻城市。
 */
import { promptAction, router } from '@kit.ArkUI';
import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { geoLocationManager } from '@kit.LocationKit';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { ResumeApi } from '../shared-core/api/resumeApi';
import type { ResumeListItem, ResumeListResponse } from '../shared-core/types/resume';
import { Res } from '../common/Res';

// ──── 数据类型（与 job-service routes.rs 契约对齐）────

/** /v1/jobs/parse 返回的结构化职位（requirements 已由服务端归一为 string[]） */
interface JdParsedJobInfo {
  position?: string;
  company?: string;
  location?: string;
  salary_range?: string;
  requirements?: string[];
}

interface JdParsedResponse {
  parsed: JdParsedJobInfo;
}

/** POST /v1/jobs/parse 请求体 */
interface JdParseRequest {
  text: string;
}

/** /v1/jobs/jd-match 返回的适配度结果（英文键名契约，score 0-1） */
interface JdMatchResultData {
  score: number;
  reasons: string[];
  gaps: string[];
  suggestions: string[];
}

interface JdMatchResponseData {
  match_id: string;
  resume_id: string;
  status?: string;
  result: JdMatchResultData;
}

/** POST /v1/jobs/jd-match 请求体 */
interface JdMatchRequest {
  jd_text: string;
  resume_id: string;
}

/** 深度匹配三维结果（英文键名契约，0-1 两位小数，-1 为未知） */
interface JdDeepResultData {
  money: number;
  ease: number;
  distance: number;
  overall: number;
  analysis: string;
  suggestions: string[];
}

/** QCC 紧凑企业数据（深度匹配返回体中的 qcc 字段） */
interface JdDeepQccData {
  source?: string;
  risk_count?: number;
}

/** 深度匹配记录（deep_match 字段） */
interface JdDeepRecordData {
  company_name?: string;
  resident_city?: string;
  resident_district?: string;
  qcc?: JdDeepQccData | null;
  result: JdDeepResultData;
}

interface JdDeepMatchResponseData {
  match_id: string;
  company_name: string;
  deep_match: JdDeepRecordData;
}

/** POST /v1/jobs/jd-deep-match 请求体 */
interface JdDeepMatchRequest {
  match_id: string;
  company_name: string;
  resident_city: string;
  resident_district: string;
}

@Entry
@Component
struct JdMatchPage {
  @State pageLoading: boolean = true;
  @State isLoggedIn: boolean = false;
  @State resumes: ResumeListItem[] = [];
  @State jdText: string = '';
  @State isParsing: boolean = false;
  @State parsedJob: JdParsedJobInfo | null = null;
  @State selectedResumeId: string = '';
  @State isMatching: boolean = false;
  @State matchRefining: boolean = false;
  private matchPollToken: number = 0;
  @State matchScorePct: number = -1;
  @State matchReasons: string[] = [];
  @State matchGaps: string[] = [];
  @State matchSuggestions: string[] = [];

  // ── 深度匹配（钱多事少离家近）──
  @State lastMatchId: string = '';
  @State deepCity: string = '';
  @State deepDistrict: string = '';
  @State deepLocating: boolean = false;
  @State showCityInput: boolean = false;
  @State cityInputText: string = '';
  @State isDeepMatching: boolean = false;
  @State deepResult: JdDeepResultData | null = null;
  @State deepQccSource: string = '';
  @State deepCompanyName: string = '';

  private networkAdapter: INetworkAdapter | null = null;
  private resumeApi: ResumeApi | null = null;
  private authAdapter: IAuthAdapter | null = null;

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.resumeApi = new ResumeApi(adapters.network);
    this.authAdapter = adapters.auth;
    const params = router.getParams() as Record<string, Object>;
    if (params) {
      const jdPrefill = (params['jdText'] as string) || '';
      if (jdPrefill) {
        this.jdText = jdPrefill;
      }
    }
    this.init();
  }

  async init(): Promise<void> {
    this.pageLoading = true;
    if (this.authAdapter) {
      try {
        this.isLoggedIn = await this.authAdapter.isLoggedIn();
      } catch (_) {
        this.isLoggedIn = false;
      }
    }
    if (this.isLoggedIn) {
      await this.loadResumes();
    }
    this.pageLoading = false;
  }

  async loadResumes(): Promise<void> {
    if (!this.resumeApi) {
      return;
    }
    try {
      const resp: ApiResponse<ResumeListResponse> = await this.resumeApi.list();
      if (resp.success && resp.data) {
        this.resumes = resp.data.resumes || [];
      }
    } catch (_) {
      // 简历列表加载失败不阻断 JD 输入，选择区展示空态即可
    }
  }

  // ── 第一步：解析 JD ──

  async parseJd(): Promise<void> {
    if (this.isParsing || this.networkAdapter === null) {
      return;
    }
    if (this.jdText.trim().length < 20) {
      promptAction.showToast({ message: $r('app.string.jd_match_need_jd'), duration: 2000 });
      return;
    }
    this.isParsing = true;
    try {
      const reqBody: JdParseRequest = { text: this.jdText.trim() };
      const resp: ApiResponse<JdParsedResponse> =
        await this.networkAdapter.post<JdParsedResponse>('/v1/jobs/parse', reqBody);
      if (resp.success && resp.data && resp.data.parsed) {
        this.parsedJob = resp.data.parsed;
      } else {
        promptAction.showToast({
          message: resp.error?.message || Res.get($r('app.string.jd_match_parse_failed')),
          duration: 2500
        });
      }
    } catch (_) {
      promptAction.showToast({ message: $r('app.string.jd_match_parse_failed'), duration: 2500 });
    } finally {
      this.isParsing = false;
    }
  }

  // ── 第二步：选定简历后开始匹配 ──

  async startMatch(): Promise<void> {
    if (this.isMatching || this.matchRefining || this.networkAdapter === null) {
      return;
    }
    if (this.jdText.trim().length < 20) {
      promptAction.showToast({ message: $r('app.string.jd_match_need_jd'), duration: 2000 });
      return;
    }
    if (this.selectedResumeId.length === 0) {
      promptAction.showToast({ message: $r('app.string.jd_match_need_resume'), duration: 2000 });
      return;
    }
    this.isMatching = true;
    try {
      const reqBody: JdMatchRequest = {
        jd_text: this.jdText.trim(),
        resume_id: this.selectedResumeId
      };
      const resp: ApiResponse<JdMatchResponseData> =
        await this.networkAdapter.post<JdMatchResponseData>('/v1/jobs/jd-match', reqBody);
      if (resp.success && resp.data && resp.data.result) {
        this.applyMatchResult(resp.data, true);
        if (resp.data.status === 'pending') {
          this.matchRefining = true;
          const token: number = Date.now();
          this.matchPollToken = token;
          this.pollMatch(resp.data.match_id, token);
        } else {
          this.matchRefining = false;
        }
      } else {
        promptAction.showToast({
          message: resp.error?.message || Res.get($r('app.string.jd_match_failed')),
          duration: 2500
        });
      }
    } catch (_) {
      promptAction.showToast({ message: $r('app.string.jd_match_failed'), duration: 2500 });
    } finally {
      this.isMatching = false;
    }
  }

  /** 先展示重合度。pending 时继续轮询，模型写回后再替换评语。 */
  private applyMatchResult(data: JdMatchResponseData, resetDeep: boolean): void {
    const result: JdMatchResultData = data.result;
    this.matchScorePct = Math.round((result.score ?? 0) * 100);
    this.matchReasons = result.reasons || [];
    this.matchGaps = result.gaps || [];
    this.matchSuggestions = result.suggestions || [];
    this.lastMatchId = data.match_id;
    if (resetDeep) {
      this.deepResult = null;
      this.deepQccSource = '';
      this.deepCompanyName = '';
      this.showCityInput = false;
    }
  }

  private async pollMatch(matchId: string, token: number): Promise<void> {
    for (let i = 0; i < 40; i++) {
      await this.waitMs(3000);
      if (this.matchPollToken !== token || this.networkAdapter === null) {
        return;
      }
      const resp: ApiResponse<JdMatchResponseData> =
        await this.networkAdapter.get<JdMatchResponseData>(`/v1/jobs/jd-match/${matchId}`);
      if (!resp.success || !resp.data || !resp.data.result) {
        continue;
      }
      if (resp.data.status === 'processed' || resp.data.status === 'partial') {
        this.applyMatchResult(resp.data, false);
        this.matchRefining = false;
        return;
      }
    }
    this.matchRefining = false;
  }

  private waitMs(ms: number): Promise<void> {
    return new Promise<void>((resolve: () => void) => {
      setTimeout(() => {
        resolve();
      }, ms);
    });
  }

  // ── 第三步：深度匹配（钱多事少离家近，QCC 二次匹配）──

  /** 深度匹配入口：已有常驻城市直接匹配；否则先定位（失败降级手动输入）。 */
  async onDeepMatchClicked(): Promise<void> {
    if (this.isDeepMatching || this.deepLocating || this.lastMatchId.length === 0) {
      return;
    }
    if (this.deepCity.length > 0) {
      await this.startDeepMatch();
      return;
    }
    await this.ensureResidentLocation();
  }

  /**
   * 常驻定位：运行时权限 → getCurrentLocation → 逆地理编码取城市/区。
   * 任一环节失败置 showCityInput=true（手动输入兜底），成功则自动发起深度匹配。
   */
  async ensureResidentLocation(): Promise<void> {
    this.deepLocating = true;
    this.showCityInput = false;
    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
      const perms: Array<Permissions> = [
        'ohos.permission.APPROXIMATELY_LOCATION',
        'ohos.permission.LOCATION'
      ];
      const grantResult = await atManager.requestPermissionsFromUser(ctx, perms);
      // 模糊定位（APPROXIMATELY_LOCATION）授权即可做城市级定位
      let located: boolean = grantResult.authResults.length > 0 && grantResult.authResults[0] === 0;
      if (located) {
        const loc: geoLocationManager.Location =
          await geoLocationManager.getCurrentLocation();
        if (geoLocationManager.isGeocoderAvailable()) {
          const req: geoLocationManager.ReverseGeoCodeRequest = {
            latitude: loc.latitude,
            longitude: loc.longitude,
            locale: 'zh',
            maxItems: 1
          };
          const addrs: Array<geoLocationManager.GeoAddress> =
            await geoLocationManager.getAddressesFromLocation(req);
          if (addrs.length > 0) {
            const addr: geoLocationManager.GeoAddress = addrs[0];
            this.deepCity = addr.locality ?? addr.subAdministrativeArea ?? '';
            this.deepDistrict = addr.subLocality ?? '';
          }
        }
      }
      if (this.deepCity.length === 0) {
        // 权限拒绝 / 定位开关关闭 / 逆地理不可用 → 手动输入兜底
        this.showCityInput = true;
        promptAction.showToast({ message: $r('app.string.jd_deep_need_city'), duration: 2500 });
      } else {
        await this.startDeepMatch();
      }
    } catch (_) {
      this.showCityInput = true;
      promptAction.showToast({ message: $r('app.string.jd_deep_need_city'), duration: 2500 });
    } finally {
      this.deepLocating = false;
    }
  }

  /** 手动输入常驻城市确认后触发（如「深圳市南山区」→ 市=深圳市，区=南山区）。 */
  async confirmCityAndDeepMatch(): Promise<void> {
    const raw: string = this.cityInputText.trim();
    if (raw.length === 0) {
      return;
    }
    const cityEnd: number = raw.indexOf('市');
    if (cityEnd >= 0 && cityEnd + 1 < raw.length) {
      this.deepCity = raw.substring(0, cityEnd + 1);
      this.deepDistrict = raw.substring(cityEnd + 1).replace('区', '').length > 0
        ? raw.substring(cityEnd + 1) : '';
    } else {
      this.deepCity = raw;
      this.deepDistrict = '';
    }
    this.showCityInput = false;
    await this.startDeepMatch();
  }

  async startDeepMatch(): Promise<void> {
    if (this.isDeepMatching || this.networkAdapter === null || this.lastMatchId.length === 0) {
      return;
    }
    if (this.deepCity.length === 0) {
      this.showCityInput = true;
      return;
    }
    this.isDeepMatching = true;
    try {
      const reqBody: JdDeepMatchRequest = {
        match_id: this.lastMatchId,
        company_name: this.parsedJob !== null ? (this.parsedJob.company ?? '') : '',
        resident_city: this.deepCity,
        resident_district: this.deepDistrict
      };
      const resp: ApiResponse<JdDeepMatchResponseData> =
        await this.networkAdapter.post<JdDeepMatchResponseData>('/v1/jobs/jd-deep-match', reqBody);
      if (resp.success && resp.data && resp.data.deep_match && resp.data.deep_match.result) {
        const rawResult: JdDeepResultData = resp.data.deep_match.result;
        this.deepResult = {
          money: rawResult.money ?? -1,
          ease: rawResult.ease ?? -1,
          distance: rawResult.distance ?? -1,
          overall: rawResult.overall ?? -1,
          analysis: rawResult.analysis ?? '',
          suggestions: rawResult.suggestions || []
        };
        this.deepQccSource = resp.data.deep_match.qcc?.source ?? '';
        this.deepCompanyName = resp.data.deep_match.company_name ?? '';
      } else {
        promptAction.showToast({
          message: resp.error?.message || Res.get($r('app.string.jd_deep_failed')),
          duration: 2500
        });
      }
    } catch (_) {
      promptAction.showToast({ message: $r('app.string.jd_deep_failed'), duration: 2500 });
    } finally {
      this.isDeepMatching = false;
    }
  }

  /** 深度维度分（-1 未知）→ 显示文本。 */
  deepScoreText(score: number): string {
    if (score < 0) {
      return Res.get($r('app.string.jd_deep_unknown'));
    }
    return Math.round(score * 100).toString() + '%';
  }

  /** 深度维度分（-1 未知）→ 进度条值 0-100。 */
  deepScoreBar(score: number): number {
    if (score < 0) {
      return 0;
    }
    return Math.round(score * 100);
  }

  // ── 导航与格式化 ──

  goBack(): void {
    router.back();
  }

  goUploadResume(): void {
    router.pushUrl({ url: 'pages/ResumePage' });
  }

  formatDate(dateStr: string): string {
    if (!dateStr) {
      return '';
    }
    try {
      const d: Date = new Date(dateStr);
      const m: number = d.getMonth() + 1;
      const day: number = d.getDate();
      return `${d.getFullYear()}-${m.toString().padStart(2, '0')}-${day.toString().padStart(2, '0')}`;
    } catch (_) {
      return dateStr.slice(0, 10);
    }
  }

  // ── 构建 ──

  build() {
    Column() {
      this.buildHeader()

      if (this.pageLoading) {
        this.buildLoading()
      } else if (!this.isLoggedIn) {
        this.buildLoginPrompt()
      } else {
        Scroll() {
          Column() {
            this.buildJdInputSection()
            if (this.parsedJob !== null) {
              this.buildParsedCard()
            }
            this.buildResumeSection()
            if (this.matchScorePct >= 0) {
              this.buildResultSection()
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ left: 16, right: 16, top: 12, bottom: 24 })
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F3F4F6')
  }

  @Builder
  buildHeader() {
    Row() {
      Text($r('app.string.resume_back'))
        .fontSize(15)
        .fontColor($r('app.color.harmony_blue'))
        .onClick(() => { this.goBack(); })

      Blank()

      Text($r('app.string.jd_match_title'))
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1F2937')

      Blank()

      Row().width(40) // 占位保持标题居中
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
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  buildLoginPrompt() {
    Column() {
      Text('📋').fontSize(56)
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
          router.pushUrl({ url: 'pages/LoginPage' });
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  // 第一步：JD 输入 + 解析
  @Builder
  buildJdInputSection() {
    Column() {
      Text($r('app.string.jd_match_step_jd'))
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor('#374151')

      TextArea({ text: this.jdText, placeholder: $r('app.string.jd_match_input_hint') })
        .height(130)
        .fontSize(14)
        .fontColor('#1F2937')
        .backgroundColor('#FFFFFF')
        .borderRadius(12)
        .margin({ top: 8 })
        .onChange((value: string) => {
          this.jdText = value;
        })

      Row() {
        Button(this.isParsing ? $r('app.string.jd_match_parsing') : $r('app.string.jd_match_btn_parse'))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .backgroundColor('#FFFFFF')
          .fontColor($r('app.color.harmony_blue'))
          .borderRadius(10)
          .height(36)
          .padding({ left: 20, right: 20 })
          .margin({ top: 8 })
          .enabled(!this.isParsing)
          .onClick(() => {
            this.parseJd();
          })

        Blank()

        if (this.isParsing) {
          LoadingProgress()
            .width(20)
            .height(20)
            .margin({ top: 8 })
            .color('#9CA3AF')
        }
      }
      .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  // 解析出的目标职位卡片（用户确认目标岗位）
  @Builder
  buildParsedCard() {
    if (this.parsedJob !== null) {
      Column() {
        Text($r('app.string.jd_match_target_title'))
          .fontSize(12)
          .fontColor('#9CA3AF')

        Text((this.parsedJob.position ?? '') || this.jdText.trim())
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1F2937')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 4 })

        Row() {
          if ((this.parsedJob.company ?? '').length > 0) {
            Text(this.parsedJob.company ?? '')
              .fontSize(12)
              .fontColor('#6B7280')
          }
          if ((this.parsedJob.location ?? '').length > 0) {
            Text(' · ' + (this.parsedJob.location ?? ''))
              .fontSize(12)
              .fontColor('#6B7280')
          }
          if ((this.parsedJob.salary_range ?? '').length > 0) {
            Text(' · ' + (this.parsedJob.salary_range ?? ''))
              .fontSize(12)
              .fontColor('#059669')
          }
        }
        .margin({ top: 4 })

        if (this.parsedJob.requirements && this.parsedJob.requirements.length > 0) {
          Column() {
            ForEach(this.parsedJob.requirements, (req: string, idx: number) => {
              Text('· ' + req)
                .fontSize(13)
                .fontColor('#374151')
                .margin({ top: 4 })
            }, (req: string, idx: number): string => `req_${idx}_${req}`)
          }
          .alignItems(HorizontalAlign.Start)
          .margin({ top: 6 })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(14)
      .backgroundColor('#FFFFFF')
      .borderRadius(12)
      .margin({ top: 12 })
    }
  }

  // 第二步：简历选择 + 开始匹配
  @Builder
  buildResumeSection() {
    Column() {
      Text($r('app.string.jd_match_step_resume'))
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor('#374151')
        .margin({ top: 20 })

      if (this.resumes.length === 0) {
        Column() {
          Text($r('app.string.jd_match_no_resumes'))
            .fontSize(14)
            .fontColor('#374151')
          Text($r('app.string.jd_match_no_resumes_hint'))
            .fontSize(12)
            .fontColor('#9CA3AF')
            .margin({ top: 4 })

          Button($r('app.string.jd_match_go_upload'))
            .fontSize(14)
            .backgroundColor($r('app.color.harmony_blue'))
            .fontColor('#FFFFFF')
            .borderRadius(10)
            .height(36)
            .padding({ left: 20, right: 20 })
            .margin({ top: 12 })
            .onClick(() => {
              this.goUploadResume();
            })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding(16)
        .backgroundColor('#FFFFFF')
        .borderRadius(12)
        .margin({ top: 8 })
      } else {
        ForEach(this.resumes, (item: ResumeListItem) => {
          Row() {
            Column() {
              Text(item.title || item.filename || Res.get($r('app.string.resume_unnamed')))
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor('#1F2937')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              Text(this.formatDate(item.uploaded_at))
                .fontSize(12)
                .fontColor('#9CA3AF')
                .margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Text(this.selectedResumeId === item.id ? '✓' : '')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FFFFFF')
              .textAlign(TextAlign.Center)
              .width(24)
              .height(24)
              .borderRadius(12)
              .backgroundColor(this.selectedResumeId === item.id ? '#2563EB' : '#E5E7EB')
          }
          .width('100%')
          .padding(14)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
          .border({
            width: 1.5,
            color: this.selectedResumeId === item.id ? '#2563EB' : '#FFFFFF'
          })
          .margin({ top: 8 })
          .onClick(() => {
            this.selectedResumeId = item.id;
          })
        }, (item: ResumeListItem): string => item.id)

        Button(this.isMatching ? $r('app.string.jd_match_matching') : $r('app.string.jd_match_btn_match'))
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .backgroundColor($r('app.color.harmony_blue'))
          .fontColor('#FFFFFF')
          .borderRadius(22)
          .height(44)
          .width('100%')
          .margin({ top: 16 })
          .enabled(!this.isMatching && !this.matchRefining)
          .onClick(() => {
            this.startMatch();
          })

        if (this.isMatching) {
          Row() {
            LoadingProgress()
              .width(18)
              .height(18)
              .color('#9CA3AF')
            Text($r('app.string.jd_match_matching'))
              .fontSize(12)
              .fontColor('#9CA3AF')
              .margin({ left: 6 })
          }
          .margin({ top: 8 })
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  // 匹配结果
  @Builder
  buildResultSection() {
    Column() {
      Text($r('app.string.jd_match_step_result'))
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor('#374151')
        .margin({ top: 20 })

      Row() {
        Progress({ value: this.matchScorePct, total: 100, type: ProgressType.Ring })
          .width(72)
          .height(72)
          .color($r('app.color.harmony_blue'))

        Column() {
          Text(this.matchScorePct.toString() + '%')
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.harmony_blue'))
          Text(this.matchRefining ? $r('app.string.jd_match_refining') : $r('app.string.jd_match_score_unit'))
            .fontSize(12)
            .fontColor('#9CA3AF')
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 16 })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding(16)
      .backgroundColor('#FFFFFF')
      .borderRadius(12)
      .margin({ top: 8 })

      this.buildResultList($r('app.string.jd_match_reasons'), this.matchReasons, '✓', '#059669')
      this.buildResultList($r('app.string.jd_match_gaps'), this.matchGaps, '!', '#D97706')
      this.buildResultList($r('app.string.jd_match_suggestions'), this.matchSuggestions, '→', '#2563EB')

      this.buildDeepMatchSection()
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  // 第三步：深度匹配入口（定位中 / 手动城市兜底 / 深度评估中 / 结果卡片）
  @Builder
  buildDeepMatchSection() {
    if (this.lastMatchId.length > 0) {
      Column() {
        Button($r('app.string.jd_deep_btn'))
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .backgroundColor('#7C3AED')
          .fontColor('#FFFFFF')
          .borderRadius(22)
          .height(44)
          .width('100%')
          .margin({ top: 16 })
          .enabled(!this.isDeepMatching && !this.deepLocating)
          .onClick(() => {
            this.onDeepMatchClicked();
          })

        if (this.deepLocating) {
          Row() {
            LoadingProgress()
              .width(18)
              .height(18)
              .color('#7C3AED')
            Text($r('app.string.jd_deep_locating'))
              .fontSize(12)
              .fontColor('#7C3AED')
              .margin({ left: 6 })
          }
          .margin({ top: 8 })
        }

        if (this.showCityInput && this.deepResult === null) {
          Column() {
            Text($r('app.string.jd_deep_location_title'))
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor('#374151')

            TextInput({ text: this.cityInputText, placeholder: $r('app.string.jd_deep_location_hint') })
              .fontSize(14)
              .fontColor('#1F2937')
              .backgroundColor('#F9FAFB')
              .borderRadius(10)
              .height(40)
              .margin({ top: 8 })
              .onChange((value: string) => {
                this.cityInputText = value;
              })

            Button($r('app.string.jd_deep_location_confirm'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .backgroundColor('#7C3AED')
              .fontColor('#FFFFFF')
              .borderRadius(18)
              .height(36)
              .padding({ left: 24, right: 24 })
              .margin({ top: 10 })
              .enabled(this.cityInputText.trim().length > 0 && !this.isDeepMatching)
              .onClick(() => {
                this.confirmCityAndDeepMatch();
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(14)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
          .margin({ top: 10 })
        }

        if (this.isDeepMatching) {
          Row() {
            LoadingProgress()
              .width(18)
              .height(18)
              .color('#7C3AED')
            Text($r('app.string.jd_deep_running'))
              .fontSize(12)
              .fontColor('#7C3AED')
              .margin({ left: 6 })
          }
          .margin({ top: 8 })
        }

        if (this.deepResult !== null) {
          this.buildDeepResultCard()
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  // 深度匹配结果卡片：三维分 + 综合 + 分析 + 建议 + QCC 数据源标签
  @Builder
  buildDeepResultCard() {
    if (this.deepResult !== null) {
      Column() {
        Row() {
          Text($r('app.string.jd_deep_section_title'))
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor('#374151')
            .layoutWeight(1)

          if (this.deepQccSource.length > 0) {
            Text($r('app.string.jd_deep_qcc_tag'))
              .fontSize(10)
              .fontColor('#7C3AED')
              .backgroundColor('#F3E8FF')
              .borderRadius(8)
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          }
        }
        .width('100%')

        if (this.deepCompanyName.length > 0) {
          Text(this.deepCompanyName + ' · ' + this.deepCity + this.deepDistrict)
            .fontSize(12)
            .fontColor('#9CA3AF')
            .margin({ top: 4 })
        }

        this.buildDeepDimRow($r('app.string.jd_deep_dim_money'), this.deepResult.money, '#059669')
        this.buildDeepDimRow($r('app.string.jd_deep_dim_ease'), this.deepResult.ease, '#2563EB')
        this.buildDeepDimRow($r('app.string.jd_deep_dim_distance'), this.deepResult.distance, '#D97706')

        Row() {
          Text($r('app.string.jd_deep_overall'))
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1F2937')

          Blank()

          Text(this.deepScoreText(this.deepResult.overall))
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor('#7C3AED')
        }
        .width('100%')
        .margin({ top: 12 })
        .padding({ top: 10 })
        .border({ width: { top: 1 }, color: '#F3F4F6' })

        if (this.deepResult.analysis.length > 0) {
          Text(this.deepResult.analysis)
            .fontSize(13)
            .fontColor('#374151')
            .lineHeight(20)
            .margin({ top: 10 })
        }

        if (this.deepResult.suggestions.length > 0) {
          Column() {
            ForEach(this.deepResult.suggestions, (tip: string, idx: number) => {
              Row() {
                Text('→')
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#7C3AED')

                Text(tip)
                  .fontSize(13)
                  .fontColor('#374151')
                  .layoutWeight(1)
                  .margin({ left: 8 })
              }
              .width('100%')
              .alignItems(VerticalAlign.Top)
              .margin({ top: 6 })
            }, (tip: string, idx: number): string => `deep_tip_${idx}_${tip}`)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .margin({ top: 8 })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(14)
      .backgroundColor('#FFFFFF')
      .borderRadius(12)
      .margin({ top: 12 })
    }
  }

  /** 单个深度维度行：标签 + 线性进度条 + 分值文本（-1 显示「未知」）。 */
  @Builder
  buildDeepDimRow(label: Resource, score: number, barColor: string) {
    Row() {
      Text(label)
        .fontSize(13)
        .fontColor('#374151')
        .width(56)

      Progress({ value: this.deepScoreBar(score), total: 100, type: ProgressType.Linear })
        .value(this.deepScoreBar(score))
        .color(barColor)
        .backgroundColor('#F3F4F6')
        .borderRadius(4)
        .height(8)
        .layoutWeight(1)

      Text(this.deepScoreText(score))
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(score < 0 ? '#9CA3AF' : barColor)
        .width(44)
        .textAlign(TextAlign.End)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .margin({ top: 10 })
  }

  @Builder
  buildResultList(label: Resource, items: string[], mark: string, markColor: string) {
    if (items.length > 0) {
      Column() {
        Text(label)
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor('#374151')

        ForEach(items, (line: string, idx: number) => {
          Row() {
            Text(mark)
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor(markColor)

            Text(line)
              .fontSize(13)
              .fontColor('#374151')
              .layoutWeight(1)
              .margin({ left: 8 })
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)
          .margin({ top: 6 })
        }, (line: string, idx: number): string => `line_${idx}_${line}`)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(14)
      .backgroundColor('#FFFFFF')
      .borderRadius(12)
      .margin({ top: 10 })
    }
  }
}
