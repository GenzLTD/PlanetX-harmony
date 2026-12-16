/**
 * 岗位详情页
 * 接收路由参数 job_id，调用 /v1/jobs/:job_id 展示详情
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { AntiPeepGuard, canUseAntiPeep } from '../security/AntiPeepGuard';
import { Res } from '../common/Res';

// 岗位详情数据类型
interface JobDetail {
  id: string;
  title: string;
  company: string;
  location: string;
  salary?: string;
  salary_range?: string;
  tags?: string[];
  description?: string;
  requirements?: string[];
  match_score?: number;
  posted_at?: string;
  company_logo?: string;
}

interface JobDetailResponse {
  job: JobDetail;
}

@Entry
@Component
struct JobDetailPage {
  @State job: JobDetail | null = null;
  @State isLoading: boolean = true;
  @State errorMsg: string = '';
  @State antiPeepSupported: boolean = false;
  @State antiPeepProtected: boolean = false;
  @State creditLoading: boolean = false;
  @State creditError: string = '';
  @State creditReport: string = '';
  @State creditSource: string = '';
  @State creditRisk: string = '';
  @State creditLegal: string = '';
  @State creditCapital: string = '';
  @State creditEstablished: string = '';
  @State creditStatus: string = '';
  @State creditIndustry: string = '';
  @State creditRiskSummary: string = '';
  @State creditExecutives: string = '';
  @State creditSummary: string = '';
  @State creditWarning: string = '';
  private networkAdapter: INetworkAdapter | null = null;
  private jobId: string = '';
  private antiPeepGuard: AntiPeepGuard = new AntiPeepGuard();

  aboutToAppear(): void {
    const params = this.getUIContext().getRouter().getParams() as Record<string, Object>;
    if (params) {
      this.jobId = (params['job_id'] as string) || '';
    }
    this.attachAntiPeepGuard();
    this.init();
  }

  aboutToDisappear(): void {
    this.antiPeepGuard.detach();
  }

  // 薪资与职位详情属敏感信息：挂载系统防窥守卫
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
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;

    if (!this.jobId) {
      this.errorMsg = Res.get($r('app.string.jobdt_missing_id'));
      this.isLoading = false;
      return;
    }

    try {
      const response: ApiResponse<JobDetailResponse> =
        await this.networkAdapter.get<JobDetailResponse>(`/v1/jobs/${this.jobId}`);
      if (response.success && response.data) {
        this.job = response.data.job;
        // 后端薪资字段为 salary_range，映射到页面渲染的 salary
        if (this.job && !this.job.salary && this.job.salary_range) {
          this.job.salary = this.job.salary_range;
        }
      } else {
        this.errorMsg = response.error?.message || Res.get($r('app.string.jobdt_load_failed'));
      }
    } catch (e) {
      const msg = (e instanceof Error) ? e.message : Res.get($r('app.string.jobdt_network_failed'));
      this.errorMsg = msg;
    }
    this.isLoading = false;
  }

  strField(row: Record<string, Object> | null, key: string): string {
    if (!row) {
      return '';
    }
    const value = row[key];
    return typeof value === 'string' ? value.trim() : '';
  }

  async ensureCreditConsent(): Promise<boolean> {
    if (!this.networkAdapter) {
      return false;
    }
    const statusResp = await this.networkAdapter.get<Record<string, Object>>('/v1/compliance/consent/status');
    if (statusResp.success && statusResp.data) {
      const status = statusResp.data['status'] as Record<string, Object>;
      if (status && status['credit_query'] === true) {
        return true;
      }
    }
    const dialog = await this.getUIContext().getPromptAction().showDialog({
      title: $r('app.string.jobdt_consent_title'),
      message: $r('app.string.jobdt_consent_message'),
      buttons: [
        { text: $r('app.string.jobdt_cancel'), color: '#6B7280' },
        { text: $r('app.string.jobdt_agree'), color: '#2563EB' }
      ]
    });
    if (dialog.index !== 1) {
      return false;
    }
    const grantBody: Record<string, Object> = { 'scope': 'credit_query' };
    const grant = await this.networkAdapter.post<Record<string, Object>>(
      '/v1/compliance/consent/grant',
      grantBody
    );
    return grant.success;
  }

  async checkCredit(): Promise<void> {
    const company = (this.job?.company || '').trim();
    if (!company || this.creditLoading || !this.networkAdapter) {
      return;
    }
    const allowed = await this.ensureCreditConsent();
    if (!allowed) {
      this.creditError = Res.get($r('app.string.jobdt_credit_need_consent'));
      return;
    }
    this.creditLoading = true;
    this.creditError = '';
    const checkBody: Record<string, Object> = { 'company_name': company };
    const response = await this.networkAdapter.post<Record<string, Object>>(
      '/v1/credit/check-company',
      checkBody
    );
    this.creditLoading = false;
    if (!response.success || !response.data) {
      this.creditError = response.error?.message || Res.get($r('app.string.jobdt_credit_unavailable'));
      return;
    }
    const body = response.data;
    const extracted = body['extracted'] as Record<string, Object>;
    const extended = body['extended'] as Record<string, Object>;
    const companyInfo = extended ? extended['company'] as Record<string, Object> : null;
    const risk = extended ? extended['risk'] as Record<string, Object> : null;
    const people = extended && extended['executives'] ? extended['executives'] as Object[] : [];
    const names: string[] = [];
    for (let i = 0; i < people.length && names.length < 5; i++) {
      const row = people[i] as Record<string, Object>;
      const name = this.strField(row, 'name') || this.strField(row, '姓名');
      if (name) {
        names.push(name);
      }
    }
    const source = this.strField(body, 'source');
    this.creditReport = this.strField(extracted, 'report_type');
    this.creditSource = (source === 'qcc' || extended) ? Res.get($r('app.string.jobdt_source_qcc')) : Res.get($r('app.string.jobdt_source_ai'));
    this.creditRisk = this.strField(risk, 'level');
    this.creditLegal = this.strField(companyInfo, 'legal_person');
    this.creditCapital = this.strField(companyInfo, 'registered_capital');
    this.creditEstablished = this.strField(companyInfo, 'established_date');
    this.creditStatus = this.strField(companyInfo, 'status');
    this.creditIndustry = this.strField(companyInfo, 'industry');
    this.creditRiskSummary = this.strField(risk, 'summary');
    this.creditExecutives = names.join('、');
    this.creditSummary = this.strField(extracted, 'summary');
    this.creditWarning = this.strField(body, 'warning');
  }

  build() {
    Column() {
      // 顶部导航栏
      Row() {
        Button({ type: ButtonType.Circle }) {
          Text('←').fontSize(20)
        }
        .width(36).height(36)
        .backgroundColor(Color.Transparent)
        .onClick(() => this.getUIContext().getRouter().back())

        Text($r('app.string.jobdt_title'))
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)

        // 占位保持居中
        Row().width(36).height(36)
      }
      .width('100%')
      .height(48)
      .padding({ left: 12, right: 12 })

      // 防窥状态指示
      this.buildPrivacyBanner()

      // 加载态
      if (this.isLoading) {
        Column() {
          LoadingProgress().width(36).height(36).color($r('app.color.harmony_blue'))
          Text($r('app.string.jobdt_loading')).fontSize(14).fontColor('#9CA3AF').margin({ top: 12 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }
      // 错误态
      else if (this.errorMsg && !this.job) {
        Column() {
          Text('😵').fontSize(48)
          Text(this.errorMsg).fontSize(15).fontColor('#6B7280').margin({ top: 12 })
          Button($r('app.string.jobdt_retry')).margin({ top: 16 }).onClick(() => {
            this.isLoading = true;
            this.errorMsg = '';
            this.init();
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }
      // 正常态
      else if (this.job) {
        Scroll() {
          Column() {
            this.buildJobCard()
            this.buildDescription()
          }
          .padding(20)
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)

        this.buildBottomBar()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F9FAFB')
  }

  @Builder
  buildPrivacyBanner() {
    if (this.antiPeepSupported) {
      Row() {
        Text(this.antiPeepProtected ? $r('app.string.jobdt_peep_on') : $r('app.string.jobdt_peep_standby'))
          .fontSize(11)
          .fontColor(this.antiPeepProtected ? '#22C55E' : '#9CA3AF')
      }
      .width('100%')
      .padding({ top: 6, bottom: 6 })
      .justifyContent(FlexAlign.Center)
      .backgroundColor('#F9FAFB')
    }
  }

  @Builder
  buildJobCard() {
    Column() {
      Row() {
        // Logo 占位
        Row() {
          Text((this.job!.company || '?').charAt(0))
            .fontSize(24).fontColor('#FFFFFF')
        }
        .width(48).height(48)
        .borderRadius(12)
        .backgroundColor($r('app.color.harmony_blue'))
        .justifyContent(FlexAlign.Center)

        Column() {
          Text(this.job!.title)
            .fontSize(18).fontWeight(FontWeight.Bold).fontColor('#1F2937')
          Text(this.job!.company)
            .fontSize(14).fontColor('#6B7280').margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 12 })
        .layoutWeight(1)

        if (this.job!.match_score) {
          Text(`${this.job!.match_score}%`)
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#10B981')
        }
      }

      Row() {
        Text(`📍 ${this.job!.location}`).fontSize(13).fontColor('#9CA3AF')
        if (this.job!.salary) {
          Text(`💰 ${this.job!.salary}`).fontSize(13).fontColor('#9CA3AF').margin({ left: 16 })
        }
        if (this.job!.posted_at) {
          Text(`📅 ${this.job!.posted_at}`).fontSize(13).fontColor('#9CA3AF').margin({ left: 16 })
        }
      }
      .margin({ top: 16 })
      .width('100%')

      if (this.job!.tags && this.job!.tags.length > 0) {
        Row() {
          ForEach(this.job!.tags, (tag: string) => {
            Text(tag)
              .fontSize(12)
              .fontColor($r('app.color.harmony_blue'))
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .backgroundColor('#EEF2FF')
              .borderRadius(8)
          }, (tag: string) => tag)
        }
        .margin({ top: 14 })
      }

      if (this.job!.company) {
        Button(this.creditLoading ? $r('app.string.jobdt_credit_checking') : (this.creditSource ? $r('app.string.jobdt_credit_checked') : $r('app.string.jobdt_credit_check')))
          .fontSize(13)
          .margin({ top: 16 })
          .enabled(!this.creditLoading)
          .onClick(() => {
            this.checkCredit();
          })
        if (this.creditError) {
          Text(this.creditError).fontSize(12).fontColor('#B45309').margin({ top: 8 })
        }
        if (this.creditSource) {
          Column() {
            Row() {
              Text(this.creditReport || Res.get($r('app.string.jobdt_credit_default_title'))).fontSize(14).fontWeight(FontWeight.Bold)
              Text(this.creditSource).fontSize(11).margin({ left: 8 })
              if (this.creditRisk) {
                Text(this.creditRisk).fontSize(11).margin({ left: 8 })
              }
            }
            .width('100%')
            if (this.creditLegal) { Text(Res.getf($r('app.string.jobdt_credit_legal'), this.creditLegal)).fontSize(12).margin({ top: 6 }) }
            if (this.creditCapital) { Text(Res.getf($r('app.string.jobdt_credit_capital'), this.creditCapital)).fontSize(12).margin({ top: 4 }) }
            if (this.creditEstablished) { Text(Res.getf($r('app.string.jobdt_credit_established'), this.creditEstablished)).fontSize(12).margin({ top: 4 }) }
            if (this.creditStatus) { Text(Res.getf($r('app.string.jobdt_credit_status'), this.creditStatus)).fontSize(12).margin({ top: 4 }) }
            if (this.creditIndustry) { Text(Res.getf($r('app.string.jobdt_credit_industry'), this.creditIndustry)).fontSize(12).margin({ top: 4 }) }
            if (this.creditRiskSummary) { Text(this.creditRiskSummary).fontSize(12).margin({ top: 6 }) }
            if (this.creditExecutives) { Text(Res.getf($r('app.string.jobdt_credit_executives'), this.creditExecutives)).fontSize(12).margin({ top: 4 }) }
            if (this.creditSummary) { Text(this.creditSummary).fontSize(12).margin({ top: 6 }) }
            if (this.creditWarning) { Text(this.creditWarning).fontSize(12).fontColor('#B45309').margin({ top: 6 }) }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(12)
          .margin({ top: 10 })
          .backgroundColor('#F9FAFB')
          .borderRadius(12)
        }
      }
    }
    .width('100%')
    .padding(20)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
  }

  @Builder
  buildDescription() {
    Column() {
      Text($r('app.string.jobdt_description'))
        .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#1F2937')

      if (this.job!.description) {
        Text(this.job!.description)
          .fontSize(14).fontColor('#4B5563').lineHeight(22).margin({ top: 10 })
      }

      if (this.job!.requirements && this.job!.requirements.length > 0) {
        Text($r('app.string.jobdt_requirements'))
          .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#1F2937')
          .margin({ top: 20 })

        Column() {
          ForEach(this.job!.requirements, (req: string, idx: number) => {
            Row() {
              Text(`${idx + 1}. ${req}`)
                .fontSize(14).fontColor('#4B5563').lineHeight(22)
            }
            .margin({ top: 6 })
          })
        }
        .margin({ top: 8 })
      }
    }
    .width('100%')
    .padding(20)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
    .margin({ top: 16 })
  }

  // 「对标此岗」：把该岗位组装成 JD 文本，带入匹配页作为成长对标尺
  benchmarkThisJob(): void {
    const job = this.job;
    if (!job) {
      return;
    }
    const lines: string[] = [job.title];
    if (job.description) {
      lines.push(job.description);
    }
    if (job.requirements && job.requirements.length > 0) {
      lines.push('任职要求：');
      job.requirements.forEach((req: string, idx: number) => {
        lines.push(`${idx + 1}. ${req}`);
      });
    }
    this.getUIContext().getRouter().pushUrl({ url: 'pages/JdMatchPage', params: { jdText: lines.join('\n') } });
  }

  @Builder
  buildBottomBar() {
    Row() {
      Button($r('app.string.jobdt_favorite'))
        .fontSize(14)
        .backgroundColor('#F3F4F6')
        .fontColor('#374151')
        .borderRadius(12)
        .height(44)
        .width(100)

      Button($r('app.string.jobdt_apply'))
        .fontSize(15).fontWeight(FontWeight.Bold)
        .backgroundColor($r('app.color.harmony_blue'))
        .fontColor('#FFFFFF')
        .borderRadius(12)
        .height(44)
        .layoutWeight(1)
        .margin({ left: 12 })
        .onClick(() => this.benchmarkThisJob())
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 12 })
    .backgroundColor('#FFFFFF')
    .shadow({ radius: 8, color: '#00000010', offsetY: -2 })
  }
}
