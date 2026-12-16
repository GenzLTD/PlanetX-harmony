/**
 * 在线简历（对标 697）
 *
 * GET  /v1/resume/online    → 结构化文档回显（每用户一份）
 * PUT  /v1/resume/online    → 全量保存
 * POST /v1/resume/improve   → 文本区 AI 润色（结果确认后替换）
 * 功能标签：评分 / 优化 / 匹配 / 预览导出（预览导出为页内切换）
 * 四板块动态增删 + 清空全部内容（二次确认）+ 必填校验提示。
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { EmptyState } from '../components/EmptyState';
import type {
  JfOnlineResumeDoc,
  JfWorkExperience,
  JfProjectExperience,
  JfEducationEntry,
  JfCertificateEntry
} from '../common/JobFairModels';
import { ONLINE_RESUME, RESUME } from '../shared-core/api/endpoints';

// ── 后端原始响应（宽松可选字段，页面负责归一化） ──

interface BasicsRaw {
  name?: string;
  phone?: string;
  email?: string;
  gender?: string;
  birthYear?: string;
  city?: string;
  education?: string;
}

interface WorkRaw {
  company?: string;
  role?: string;
  startDate?: string;
  endDate?: string;
  content?: string;
}

interface ProjRaw {
  name?: string;
  role?: string;
  content?: string;
}

interface EduRaw {
  school?: string;
  degree?: string;
  major?: string;
  period?: string;
}

interface CertRaw {
  name?: string;
  note?: string;
}

interface DocRaw {
  basics?: BasicsRaw;
  summary?: string;
  workExperiences?: WorkRaw[];
  projectExperiences?: ProjRaw[];
  educations?: EduRaw[];
  certificates?: CertRaw[];
}

interface OnlineResumeRawResp {
  doc?: DocRaw | null;
  last_saved_at?: string | null;
}

interface ImproveSuggestionRaw {
  area?: string;
  issue?: string;
  advice?: string;
  example?: string;
}

interface ImprovementsRaw {
  overall_score?: number;
  strengths?: string[];
  weaknesses?: string[];
  suggestions?: ImproveSuggestionRaw[];
  summary?: string;
}

interface ImproveRawResp {
  improvements?: ImprovementsRaw;
}

// ── 请求体 ──

interface OnlineSaveBody {
  doc: JfOnlineResumeDoc;
}

interface ImproveBody {
  resume_text: string;
  focus: string;
}

// ── 行模型（uid 供 ForEach 稳定 key；入库时剥离） ──

interface WorkExpRow extends JfWorkExperience {
  uid: string;
}

interface ProjExpRow extends JfProjectExperience {
  uid: string;
}

interface EduRow extends JfEducationEntry {
  uid: string;
}

interface CertRow extends JfCertificateEntry {
  uid: string;
}

@Entry
@Component
struct OnlineResumePage {
  @State isLoggedIn: boolean = true;
  @State isLoading: boolean = true;
  @State errorMsg: string = '';
  @State isSaving: boolean = false;
  @State isPolishing: boolean = false;
  @State isPreview: boolean = false;
  // 基本信息
  @State name: string = '';
  @State phone: string = '';
  @State email: string = '';
  @State gender: string = '';
  @State birthYear: string = '';
  @State city: string = '';
  @State education: string = '';
  // 文本区
  @State summary: string = '';
  // 动态板块
  @State workRows: WorkExpRow[] = [];
  @State projRows: ProjExpRow[] = [];
  @State eduRows: EduRow[] = [];
  @State certRows: CertRow[] = [];

  private uidSeed: number = 0;
  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;

  // ==================== 生命周期 ====================

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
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
    this.loadDoc();
  }

  // ==================== 数据加载 ====================

  async loadDoc(): Promise<void> {
    if (this.networkAdapter === null) {
      this.errorMsg = Res.get($r('app.string.jf_load_fail'));
      this.isLoading = false;
      return;
    }
    this.isLoading = true;
    this.errorMsg = '';
    try {
      const resp: ApiResponse<OnlineResumeRawResp> =
        await this.networkAdapter.get<OnlineResumeRawResp>(ONLINE_RESUME.GET);
      if (resp.success && resp.data) {
        const doc: DocRaw | null | undefined = resp.data.doc;
        if (doc) {
          this.applyDoc(doc);
        } else {
          this.clearForm();
        }
      } else {
        this.errorMsg = resp.error ? resp.error.message : Res.get($r('app.string.jf_load_fail'));
      }
    } catch (e) {
      this.errorMsg = Res.get($r('app.string.jf_load_fail'));
    } finally {
      this.isLoading = false;
    }
  }

  private applyDoc(doc: DocRaw): void {
    const basics: BasicsRaw | undefined = doc.basics;
    this.name = basics && basics.name ? basics.name : '';
    this.phone = basics && basics.phone ? basics.phone : '';
    this.email = basics && basics.email ? basics.email : '';
    this.gender = basics && basics.gender ? basics.gender : '';
    this.birthYear = basics && basics.birthYear ? basics.birthYear : '';
    this.city = basics && basics.city ? basics.city : '';
    this.education = basics && basics.education ? basics.education : '';
    this.summary = doc.summary ? doc.summary : '';

    const works: WorkExpRow[] = [];
    const rawWorks: WorkRaw[] = doc.workExperiences ? doc.workExperiences : [];
    for (let i = 0; i < rawWorks.length; i++) {
      const w: WorkRaw = rawWorks[i];
      works.push({
        uid: this.makeUid(),
        company: w.company ? w.company : '',
        role: w.role ? w.role : '',
        startDate: w.startDate ? w.startDate : '',
        endDate: w.endDate ? w.endDate : '',
        content: w.content ? w.content : ''
      });
    }
    this.workRows = works;

    const projs: ProjExpRow[] = [];
    const rawProjs: ProjRaw[] = doc.projectExperiences ? doc.projectExperiences : [];
    for (let i = 0; i < rawProjs.length; i++) {
      const p: ProjRaw = rawProjs[i];
      projs.push({
        uid: this.makeUid(),
        name: p.name ? p.name : '',
        role: p.role ? p.role : '',
        content: p.content ? p.content : ''
      });
    }
    this.projRows = projs;

    const edus: EduRow[] = [];
    const rawEdus: EduRaw[] = doc.educations ? doc.educations : [];
    for (let i = 0; i < rawEdus.length; i++) {
      const e: EduRaw = rawEdus[i];
      edus.push({
        uid: this.makeUid(),
        school: e.school ? e.school : '',
        degree: e.degree ? e.degree : '',
        major: e.major ? e.major : '',
        period: e.period ? e.period : ''
      });
    }
    this.eduRows = edus;

    const certs: CertRow[] = [];
    const rawCerts: CertRaw[] = doc.certificates ? doc.certificates : [];
    for (let i = 0; i < rawCerts.length; i++) {
      const c: CertRaw = rawCerts[i];
      certs.push({
        uid: this.makeUid(),
        name: c.name ? c.name : '',
        note: c.note ? c.note : ''
      });
    }
    this.certRows = certs;
  }

  private makeUid(): string {
    this.uidSeed = this.uidSeed + 1;
    return 'r' + this.uidSeed.toString() + '_' + Date.now().toString();
  }

  private clearForm(): void {
    this.name = '';
    this.phone = '';
    this.email = '';
    this.gender = '';
    this.birthYear = '';
    this.city = '';
    this.education = '';
    this.summary = '';
    this.workRows = [];
    this.projRows = [];
    this.eduRows = [];
    this.certRows = [];
  }

  private buildDoc(): JfOnlineResumeDoc {
    const works: JfWorkExperience[] = [];
    for (let i = 0; i < this.workRows.length; i++) {
      const r: WorkExpRow = this.workRows[i];
      works.push({
        company: r.company,
        role: r.role,
        startDate: r.startDate,
        endDate: r.endDate,
        content: r.content
      });
    }
    const projs: JfProjectExperience[] = [];
    for (let i = 0; i < this.projRows.length; i++) {
      const r: ProjExpRow = this.projRows[i];
      projs.push({ name: r.name, role: r.role, content: r.content });
    }
    const edus: JfEducationEntry[] = [];
    for (let i = 0; i < this.eduRows.length; i++) {
      const r: EduRow = this.eduRows[i];
      edus.push({ school: r.school, degree: r.degree, major: r.major, period: r.period });
    }
    const certs: JfCertificateEntry[] = [];
    for (let i = 0; i < this.certRows.length; i++) {
      const r: CertRow = this.certRows[i];
      certs.push({ name: r.name, note: r.note });
    }
    return {
      basics: {
        name: this.name,
        phone: this.phone,
        email: this.email,
        gender: this.gender,
        birthYear: this.birthYear,
        city: this.city,
        education: this.education
      },
      summary: this.summary,
      workExperiences: works,
      projectExperiences: projs,
      educations: edus,
      certificates: certs
    };
  }

  // ==================== 保存 ====================

  async saveDoc(): Promise<void> {
    // 必填校验：姓名 / 手机号
    if (this.name.trim().length === 0) {
      this.getUIContext().getPromptAction().showToast({
        message: Res.getf($r('app.string.jf_field_required'), Res.get($r('app.string.jf_field_name'))),
        duration: 2000
      });
      return;
    }
    if (this.phone.trim().length === 0) {
      this.getUIContext().getPromptAction().showToast({
        message: Res.getf($r('app.string.jf_field_required'), Res.get($r('app.string.jf_field_phone'))),
        duration: 2000
      });
      return;
    }
    if (this.networkAdapter === null || this.isSaving) {
      return;
    }
    this.isSaving = true;
    try {
      const body: OnlineSaveBody = { doc: this.buildDoc() };
      const resp: ApiResponse<object> =
        await this.networkAdapter.put<object>(ONLINE_RESUME.SAVE, body);
      if (resp.success) {
        this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_resume_saved')), duration: 1500 });
      } else {
        const msg: string = resp.error ? resp.error.message : Res.get($r('app.string.jf_resume_save_fail'));
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
      }
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_resume_save_fail')), duration: 2000 });
    } finally {
      this.isSaving = false;
    }
  }

  // ==================== AI 润色 ====================

  /** 调 /v1/resume/improve，返回润色结果，用户确认后替换（onApply） */
  async polishText(text: string, focus: string, onApply: (polished: string) => void): Promise<void> {
    if (this.networkAdapter === null || this.isPolishing) {
      return;
    }
    if (text.trim().length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_score_empty_guide')), duration: 2000 });
      return;
    }
    this.isPolishing = true;
    try {
      const body: ImproveBody = { resume_text: text, focus: focus };
      const resp: ApiResponse<ImproveRawResp> =
        await this.networkAdapter.post<ImproveRawResp>(RESUME.IMPROVE, body);
      if (resp.success && resp.data && resp.data.improvements) {
        const improvements: ImprovementsRaw = resp.data.improvements;
        const suggestions: ImproveSuggestionRaw[] = improvements.suggestions ? improvements.suggestions : [];
        let example: string = '';
        let advice: string = improvements.summary ? improvements.summary : '';
        if (suggestions.length > 0) {
          if (suggestions[0].example && suggestions[0].example.length > 0) {
            example = suggestions[0].example;
          }
          if (suggestions[0].advice && suggestions[0].advice.length > 0) {
            advice = suggestions[0].advice;
          }
        }
        if (example.length > 0) {
          this.getUIContext().showAlertDialog({
            title: Res.get($r('app.string.jf_ai_polish')),
            message: example,
            primaryButton: {
              value: Res.get($r('app.string.jf_btn_cancel')),
              action: (): void => {
              }
            },
            secondaryButton: {
              value: Res.get($r('app.string.jf_btn_confirm')),
              action: (): void => {
                onApply(example);
              }
            }
          });
        } else {
          this.getUIContext().showAlertDialog({
            title: Res.get($r('app.string.jf_ai_polish')),
            message: advice.length > 0 ? advice : Res.get($r('app.string.jf_polish_ok')),
            primaryButton: {
              value: Res.get($r('app.string.jf_btn_confirm')),
              action: (): void => {
              }
            }
          });
        }
      } else {
        this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_polish_fail')), duration: 2000 });
      }
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_polish_fail')), duration: 2000 });
    } finally {
      this.isPolishing = false;
    }
  }

  // ==================== 行编辑（field 数字码定位，重建数组触发 V1 刷新） ====================

  private setWork(uid: string, field: number, value: string): void {
    const next: WorkExpRow[] = [];
    for (let i = 0; i < this.workRows.length; i++) {
      const r: WorkExpRow = this.workRows[i];
      if (r.uid === uid) {
        next.push({
          uid: r.uid,
          company: field === 0 ? value : r.company,
          role: field === 1 ? value : r.role,
          startDate: field === 2 ? value : r.startDate,
          endDate: field === 3 ? value : r.endDate,
          content: field === 4 ? value : r.content
        });
      } else {
        next.push(r);
      }
    }
    this.workRows = next;
  }

  private setProj(uid: string, field: number, value: string): void {
    const next: ProjExpRow[] = [];
    for (let i = 0; i < this.projRows.length; i++) {
      const r: ProjExpRow = this.projRows[i];
      if (r.uid === uid) {
        next.push({
          uid: r.uid,
          name: field === 0 ? value : r.name,
          role: field === 1 ? value : r.role,
          content: field === 2 ? value : r.content
        });
      } else {
        next.push(r);
      }
    }
    this.projRows = next;
  }

  private setEdu(uid: string, field: number, value: string): void {
    const next: EduRow[] = [];
    for (let i = 0; i < this.eduRows.length; i++) {
      const r: EduRow = this.eduRows[i];
      if (r.uid === uid) {
        next.push({
          uid: r.uid,
          school: field === 0 ? value : r.school,
          degree: field === 1 ? value : r.degree,
          major: field === 2 ? value : r.major,
          period: field === 3 ? value : r.period
        });
      } else {
        next.push(r);
      }
    }
    this.eduRows = next;
  }

  private setCert(uid: string, field: number, value: string): void {
    const next: CertRow[] = [];
    for (let i = 0; i < this.certRows.length; i++) {
      const r: CertRow = this.certRows[i];
      if (r.uid === uid) {
        next.push({
          uid: r.uid,
          name: field === 0 ? value : r.name,
          note: field === 1 ? value : r.note
        });
      } else {
        next.push(r);
      }
    }
    this.certRows = next;
  }

  private addWork(): void {
    const rows: WorkExpRow[] = this.workRows.slice(0);
    rows.push({ uid: this.makeUid(), company: '', role: '', startDate: '', endDate: '', content: '' });
    this.workRows = rows;
  }

  private removeWork(uid: string): void {
    const rows: WorkExpRow[] = [];
    for (let i = 0; i < this.workRows.length; i++) {
      if (this.workRows[i].uid !== uid) {
        rows.push(this.workRows[i]);
      }
    }
    this.workRows = rows;
  }

  private addProj(): void {
    const rows: ProjExpRow[] = this.projRows.slice(0);
    rows.push({ uid: this.makeUid(), name: '', role: '', content: '' });
    this.projRows = rows;
  }

  private removeProj(uid: string): void {
    const rows: ProjExpRow[] = [];
    for (let i = 0; i < this.projRows.length; i++) {
      if (this.projRows[i].uid !== uid) {
        rows.push(this.projRows[i]);
      }
    }
    this.projRows = rows;
  }

  private addEdu(): void {
    const rows: EduRow[] = this.eduRows.slice(0);
    rows.push({ uid: this.makeUid(), school: '', degree: '', major: '', period: '' });
    this.eduRows = rows;
  }

  private removeEdu(uid: string): void {
    const rows: EduRow[] = [];
    for (let i = 0; i < this.eduRows.length; i++) {
      if (this.eduRows[i].uid !== uid) {
        rows.push(this.eduRows[i]);
      }
    }
    this.eduRows = rows;
  }

  private addCert(): void {
    const rows: CertRow[] = this.certRows.slice(0);
    rows.push({ uid: this.makeUid(), name: '', note: '' });
    this.certRows = rows;
  }

  private removeCert(uid: string): void {
    const rows: CertRow[] = [];
    for (let i = 0; i < this.certRows.length; i++) {
      if (this.certRows[i].uid !== uid) {
        rows.push(this.certRows[i]);
      }
    }
    this.certRows = rows;
  }

  // ==================== 交互 ====================

  /** 功能标签：评分 / 优化 / 匹配 / 预览导出 */
  goScore(): void {
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/ConfirmServicePage',
      params: { 'service': 'score' as Object, 'source': 'online' as Object } as Record<string, Object>
    });
  }

  goOptimize(): void {
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/ResumeScorePage',
      params: { 'segment': 'improve' as Object, 'source': 'online' as Object } as Record<string, Object>
    });
  }

  goMatch(): void {
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/ConfirmServicePage',
      params: { 'service': 'match' as Object, 'source': 'online' as Object } as Record<string, Object>
    });
  }

  /** 预览导出：页内预览模式切换（进入预览前自动暂存，防未保存数据丢失） */
  togglePreview(): void {
    if (!this.isPreview && this.hasDraftContent()) {
      this.saveDoc();
    }
    this.isPreview = !this.isPreview;
  }

  /** 是否有已填写内容（决定进入预览前是否自动暂存） */
  hasDraftContent(): boolean {
    if (this.name.length > 0 || this.summary.length > 0) {
      return true;
    }
    return this.workRows.length > 0 || this.projRows.length > 0 ||
      this.eduRows.length > 0 || this.certRows.length > 0;
  }

  /** 清空全部内容（二次确认） */
  confirmClearAll(): void {
    this.getUIContext().showAlertDialog({
      title: Res.get($r('app.string.jf_clear_all')),
      message: Res.get($r('app.string.jf_clear_confirm')),
      primaryButton: {
        value: Res.get($r('app.string.jf_btn_cancel')),
        action: (): void => {
        }
      },
      secondaryButton: {
        value: Res.get($r('app.string.jf_btn_confirm')),
        action: (): void => {
          this.clearAll();
        }
      }
    });
  }

  private clearAll(): void {
    this.clearForm();
    this.isPreview = false;
    if (this.networkAdapter !== null) {
      const body: OnlineSaveBody = { doc: this.buildDoc() };
      this.networkAdapter.put<object>(ONLINE_RESUME.SAVE, body);
    }
  }

  goBack(): void {
    this.getUIContext().getRouter().back();
  }

  goLogin(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
  }

  // ==================== 通用 Builder ====================

  @Builder
  fieldInput(labelText: string, hintText: string, value: string, onChange: (v: string) => void) {
    Column({ space: Spacing.SpaceXS }) {
      Text(labelText)
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextSecondary)
      TextInput({ text: value, placeholder: hintText })
        .height(Spacing.InputHeight)
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextPrimary)
        .placeholderColor(Colors.TextTertiary)
        .placeholderFont({ size: Typography.FontBody })
        .backgroundColor(Colors.BgPage)
        .borderRadius(Spacing.RadiusMD)
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
        .onChange((v: string) => {
          onChange(v);
        })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  sectionHeader(titleText: string) {
    Text(titleText)
      .fontSize(Typography.FontSubtitle)
      .fontWeight(Typography.WeightBold)
      .fontColor(Colors.TextPrimary)
      .width('100%')
      .margin({ top: Spacing.SpaceML, bottom: Spacing.SpaceSM })
  }

  @Builder
  addEntryButton(labelText: string, onTap: () => void) {
    Text(labelText)
      .fontSize(Typography.FontBody)
      .fontColor(Colors.HarmonyBlue)
      .textAlign(TextAlign.Center)
      .width('100%')
      .height(44)
      .border({
        width: 1,
        color: Colors.BorderLight,
        style: BorderStyle.Dashed
      })
      .borderRadius(Spacing.RadiusMD)
      .margin({ top: Spacing.SpaceSM })
      .onClick(() => {
        onTap();
      })
  }

  @Builder
  polishButton(text: string, focus: string, onApply: (v: string) => void) {
    Row({ space: Spacing.SpaceXS }) {
      Text('✨')
        .fontSize(Typography.FontCaption)
      Text(this.isPolishing ? Res.get($r('app.string.home_loading')) : Res.get($r('app.string.jf_ai_polish')))
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.HarmonyBlue)
    }
    .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
    .borderRadius(Spacing.RadiusCapsule)
    .backgroundColor(Colors.TagBlueBg)
    .margin({ top: Spacing.SpaceSM })
    .onClick(() => {
      this.polishText(text, focus, onApply);
    })
  }

  @Builder
  removeEntryButton(uid: string, onRemove: (u: string) => void) {
    Text($r('app.string.jf_remove_entry'))
      .fontSize(Typography.FontCaption)
      .fontColor(Colors.TextTertiary)
      .padding({ left: Spacing.SpaceSM, right: Spacing.SpaceSM, top: 4, bottom: 4 })
      .borderRadius(Spacing.RadiusCapsule)
      .onClick(() => {
        onRemove(uid);
      })
  }

  // ==================== 构建 ====================

  build() {
    Column() {
      // ── 顶部标题：在线简历 ──
      Row() {
        Text('‹')
          .fontSize(26)
          .fontColor(Colors.TextPrimary)
          .onClick(() => this.goBack())
        Text($r('app.string.jf_online_resume_title'))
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
              this.loadDoc();
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        // ── 功能标签：评分 / 优化 / 匹配 / 预览导出 ──
        Row({ space: Spacing.SpaceSM }) {
          Text($r('app.string.jf_tab_score'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
            .backgroundColor(Colors.BgCard)
            .borderRadius(Spacing.RadiusCapsule)
            .border({ width: 1, color: Colors.BorderLight })
            .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
            .onClick(() => {
              this.goScore();
            })
          Text($r('app.string.jf_tab_optimize'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
            .backgroundColor(Colors.BgCard)
            .borderRadius(Spacing.RadiusCapsule)
            .border({ width: 1, color: Colors.BorderLight })
            .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
            .onClick(() => {
              this.goOptimize();
            })
          Text($r('app.string.jf_tab_match'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
            .backgroundColor(Colors.BgCard)
            .borderRadius(Spacing.RadiusCapsule)
            .border({ width: 1, color: Colors.BorderLight })
            .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
            .onClick(() => {
              this.goMatch();
            })
          Text($r('app.string.jf_tab_preview'))
            .fontSize(Typography.FontCaption)
            .fontWeight(Typography.WeightMedium)
            .fontColor(this.isPreview ? Colors.TextInverse : Colors.HarmonyBlue)
            .backgroundColor(this.isPreview ? Colors.HarmonyBlue : Colors.TagBlueBg)
            .borderRadius(Spacing.RadiusCapsule)
            .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
            .onClick(() => {
              this.togglePreview();
            })
        }
        .width('100%')
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, bottom: Spacing.SpaceSM })

        // ── 主体：预览 / 编辑 ──
        Scroll() {
          Column() {
            if (this.isPreview) {
              this.buildPreview()
            } else {
              this.buildEditForm()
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

        // ── 底部操作栏：预览导出 / 清空全部内容 ──
        Row({ space: Spacing.SpaceMD }) {
          Text(this.isPreview ? Res.get($r('app.string.jf_preview_title')) : Res.get($r('app.string.jf_preview_export')))
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightMedium)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.HarmonyBlue)
            .borderRadius(Spacing.RadiusCapsule)
            .height(Spacing.ButtonHeight)
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.togglePreview();
            })

          Text($r('app.string.jf_clear_all'))
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightMedium)
            .fontColor(Colors.TextSecondary)
            .backgroundColor(Colors.BgCard)
            .borderRadius(Spacing.RadiusCapsule)
            .border({ width: 1, color: Colors.BorderLight })
            .height(Spacing.ButtonHeight)
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.confirmClearAll();
            })
        }
        .width('100%')
        .padding({
          left: Spacing.SpaceMD,
          right: Spacing.SpaceMD,
          top: Spacing.SpaceSM,
          bottom: Spacing.SpaceMD
        })
        .backgroundColor(Colors.BgPage)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  // ── 编辑表单 ──
  @Builder
  buildEditForm() {
    Column() {
      // 基本信息板块
      this.sectionHeader(Res.get($r('app.string.jf_basics_section')))
      Column({ space: Spacing.SpaceMD }) {
        this.fieldInput(Res.get($r('app.string.jf_field_name')), Res.get($r('app.string.jf_field_name_hint')),
          this.name, (v: string): void => {
            this.name = v;
          })
        this.fieldInput(Res.get($r('app.string.jf_field_phone')), Res.get($r('app.string.jf_field_phone_hint')),
          this.phone, (v: string): void => {
            this.phone = v;
          })
        this.fieldInput(Res.get($r('app.string.jf_field_email')), Res.get($r('app.string.jf_field_email_hint')),
          this.email, (v: string): void => {
            this.email = v;
          })
        this.fieldInput(Res.get($r('app.string.jf_field_gender')), '',
          this.gender, (v: string): void => {
            this.gender = v;
          })
        this.fieldInput(Res.get($r('app.string.jf_field_birth_year')), '',
          this.birthYear, (v: string): void => {
            this.birthYear = v;
          })
        this.fieldInput(Res.get($r('app.string.jf_field_city')), '',
          this.city, (v: string): void => {
            this.city = v;
          })
        this.fieldInput(Res.get($r('app.string.jf_field_education')), Res.get($r('app.string.jf_field_degree_hint')),
          this.education, (v: string): void => {
            this.education = v;
          })
      }
      .width('100%')
      .padding(Spacing.SpaceMD)
      .backgroundColor(Colors.BgCard)
      .borderRadius(Spacing.RadiusLG)

      // 工作经历板块
      this.sectionHeader(Res.get($r('app.string.jf_section_work')))
      ForEach(this.workRows, (work: WorkExpRow, index: number) => {
        Column() {
          Row() {
            Text(Res.getf($r('app.string.jf_work_entry'), (index + 1).toString()))
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
              .layoutWeight(1)
            this.removeEntryButton(work.uid, (u: string): void => {
              this.removeWork(u);
            })
          }
          .width('100%')

          Column({ space: Spacing.SpaceMD }) {
            this.fieldInput(Res.get($r('app.string.jf_field_name')), '', work.company, (v: string): void => {
              this.setWork(work.uid, 0, v);
            })
            this.fieldInput(Res.get($r('app.string.jf_field_role')), '', work.role, (v: string): void => {
              this.setWork(work.uid, 1, v);
            })
            this.fieldInput(Res.get($r('app.string.jf_field_start_date')), '', work.startDate, (v: string): void => {
              this.setWork(work.uid, 2, v);
            })
            this.fieldInput(Res.get($r('app.string.jf_field_end_date')), '', work.endDate, (v: string): void => {
              this.setWork(work.uid, 3, v);
            })
          }
          .width('100%')
          .margin({ top: Spacing.SpaceSM })

          Text($r('app.string.jf_work_content_label'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
            .width('100%')
            .margin({ top: Spacing.SpaceSM })
          TextArea({ text: work.content, placeholder: Res.get($r('app.string.jf_work_content_hint')) })
            .height(88)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextPrimary)
            .placeholderColor(Colors.TextTertiary)
            .backgroundColor(Colors.BgPage)
            .borderRadius(Spacing.RadiusMD)
            .padding(Spacing.SpaceSM)
            .onChange((v: string) => {
              this.setWork(work.uid, 4, v);
            })
          this.polishButton(work.content, 'experience', (v: string): void => {
            this.setWork(work.uid, 4, v);
          })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding(Spacing.SpaceMD)
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusLG)
        .margin({ bottom: Spacing.SpaceMS })
      }, (work: WorkExpRow) => work.uid)
      this.addEntryButton(Res.get($r('app.string.jf_add_work')), (): void => {
        this.addWork();
      })

      // 项目经历板块
      this.sectionHeader(Res.get($r('app.string.jf_section_project')))
      ForEach(this.projRows, (proj: ProjExpRow, index: number) => {
        Column() {
          Row() {
            Text(Res.getf($r('app.string.jf_project_entry'), (index + 1).toString()))
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
              .layoutWeight(1)
            this.removeEntryButton(proj.uid, (u: string): void => {
              this.removeProj(u);
            })
          }
          .width('100%')

          Column({ space: Spacing.SpaceMD }) {
            this.fieldInput(Res.get($r('app.string.jf_proj_name')), '', proj.name, (v: string): void => {
              this.setProj(proj.uid, 0, v);
            })
            this.fieldInput(Res.get($r('app.string.jf_field_proj_role')), '', proj.role, (v: string): void => {
              this.setProj(proj.uid, 1, v);
            })
          }
          .width('100%')
          .margin({ top: Spacing.SpaceSM })

          Text($r('app.string.jf_proj_content_label'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
            .width('100%')
            .margin({ top: Spacing.SpaceSM })
          TextArea({ text: proj.content, placeholder: Res.get($r('app.string.jf_proj_content_hint')) })
            .height(88)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextPrimary)
            .placeholderColor(Colors.TextTertiary)
            .backgroundColor(Colors.BgPage)
            .borderRadius(Spacing.RadiusMD)
            .padding(Spacing.SpaceSM)
            .onChange((v: string) => {
              this.setProj(proj.uid, 2, v);
            })
          this.polishButton(proj.content, 'experience', (v: string): void => {
            this.setProj(proj.uid, 2, v);
          })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding(Spacing.SpaceMD)
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusLG)
        .margin({ bottom: Spacing.SpaceMS })
      }, (proj: ProjExpRow) => proj.uid)
      this.addEntryButton(Res.get($r('app.string.jf_add_project')), (): void => {
        this.addProj();
      })

      // 教育经历板块
      this.sectionHeader(Res.get($r('app.string.jf_section_education')))
      ForEach(this.eduRows, (edu: EduRow, index: number) => {
        Column() {
          Row() {
            Text(Res.getf($r('app.string.jf_education_entry'), (index + 1).toString()))
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
              .layoutWeight(1)
            this.removeEntryButton(edu.uid, (u: string): void => {
              this.removeEdu(u);
            })
          }
          .width('100%')

          Column({ space: Spacing.SpaceMD }) {
            this.fieldInput(Res.get($r('app.string.jf_field_university')), '', edu.school, (v: string): void => {
              this.setEdu(edu.uid, 0, v);
            })
            this.fieldInput(Res.get($r('app.string.jf_field_degree')), Res.get($r('app.string.jf_field_degree_hint')),
              edu.degree, (v: string): void => {
                this.setEdu(edu.uid, 1, v);
              })
            this.fieldInput(Res.get($r('app.string.jf_field_major')), Res.get($r('app.string.jf_field_major_hint')),
              edu.major, (v: string): void => {
                this.setEdu(edu.uid, 2, v);
              })
            this.fieldInput(Res.get($r('app.string.jf_field_period')), '', edu.period, (v: string): void => {
              this.setEdu(edu.uid, 3, v);
            })
          }
          .width('100%')
          .margin({ top: Spacing.SpaceSM })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding(Spacing.SpaceMD)
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusLG)
        .margin({ bottom: Spacing.SpaceMS })
      }, (edu: EduRow) => edu.uid)
      this.addEntryButton(Res.get($r('app.string.jf_add_education')), (): void => {
        this.addEdu();
      })

      // 证书荣誉板块
      this.sectionHeader(Res.get($r('app.string.jf_section_certificate')))
      ForEach(this.certRows, (cert: CertRow, index: number) => {
        Column() {
          Row() {
            Text(Res.getf($r('app.string.jf_certificate_entry'), (index + 1).toString()))
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
              .layoutWeight(1)
            this.removeEntryButton(cert.uid, (u: string): void => {
              this.removeCert(u);
            })
          }
          .width('100%')

          Column({ space: Spacing.SpaceMD }) {
            this.fieldInput(Res.get($r('app.string.jf_cert_name')), '', cert.name, (v: string): void => {
              this.setCert(cert.uid, 0, v);
            })
            this.fieldInput(Res.get($r('app.string.jf_cert_note')), '', cert.note, (v: string): void => {
              this.setCert(cert.uid, 1, v);
            })
          }
          .width('100%')
          .margin({ top: Spacing.SpaceSM })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding(Spacing.SpaceMD)
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusLG)
        .margin({ bottom: Spacing.SpaceMS })
      }, (cert: CertRow) => cert.uid)
      this.addEntryButton(Res.get($r('app.string.jf_add_certificate')), (): void => {
        this.addCert();
      })

      // 自我评价板块
      this.sectionHeader(Res.get($r('app.string.jf_summary_label')))
      Column() {
        TextArea({ text: this.summary, placeholder: Res.get($r('app.string.jf_summary_hint')) })
          .height(100)
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextPrimary)
          .placeholderColor(Colors.TextTertiary)
          .backgroundColor(Colors.BgPage)
          .borderRadius(Spacing.RadiusMD)
          .padding(Spacing.SpaceSM)
          .onChange((v: string) => {
            this.summary = v;
          })
        this.polishButton(this.summary, 'overall', (v: string): void => {
          this.summary = v;
        })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(Spacing.SpaceMD)
      .backgroundColor(Colors.BgCard)
      .borderRadius(Spacing.RadiusLG)
      // 保存由底部「预览导出」按钮承担（进入预览前自动暂存），表单底部不再放独立保存按钮（对标 697）
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  // ── 预览视图 ──
  @Builder
  buildPreview() {
    Column() {
      Text(Res.get($r('app.string.jf_preview_title')))
        .fontSize(Typography.FontSubtitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .width('100%')
        .textAlign(TextAlign.Center)
        .margin({ top: Spacing.SpaceSM, bottom: Spacing.SpaceMD })

      Column() {
        Text(this.name.length > 0 ? this.name : Res.get($r('app.string.jf_online_resume_title')))
          .fontSize(Typography.FontSubtitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .width('100%')

        Text(this.buildContactLine())
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextSecondary)
          .width('100%')
          .margin({ top: Spacing.SpaceXS })

        if (this.summary.length > 0) {
          Text($r('app.string.jf_summary_label'))
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .width('100%')
            .margin({ top: Spacing.SpaceMD })
          Text(this.summary)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextSecondary)
            .lineHeight(Typography.LineBody)
            .width('100%')
            .margin({ top: Spacing.SpaceXS })
        }

        ForEach(this.workRows, (work: WorkExpRow, index: number) => {
          Column() {
            Text(Res.getf($r('app.string.jf_work_entry'), (index + 1).toString()))
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
              .width('100%')
            Text(work.company + ' · ' + work.role)
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextSecondary)
              .width('100%')
              .margin({ top: Spacing.SpaceXS })
            if (work.content.length > 0) {
              Text(work.content)
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.TextTertiary)
                .lineHeight(Typography.LineBody)
                .width('100%')
                .margin({ top: Spacing.SpaceXS })
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .margin({ top: Spacing.SpaceMD })
        }, (work: WorkExpRow) => work.uid)

        ForEach(this.eduRows, (edu: EduRow, index: number) => {
          Column() {
            Text(Res.getf($r('app.string.jf_education_entry'), (index + 1).toString()))
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
              .width('100%')
            Text(edu.school + ' · ' + edu.degree + ' · ' + edu.major)
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextSecondary)
              .width('100%')
              .margin({ top: Spacing.SpaceXS })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .margin({ top: Spacing.SpaceMD })
        }, (edu: EduRow) => edu.uid)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(Spacing.SpaceLG)
      .backgroundColor(Colors.BgCard)
      .borderRadius(Spacing.RadiusLG)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** 预览联系方式行 */
  private buildContactLine(): string {
    const parts: string[] = [];
    if (this.phone.length > 0) {
      parts.push(this.phone);
    }
    if (this.email.length > 0) {
      parts.push(this.email);
    }
    if (this.city.length > 0) {
      parts.push(this.city);
    }
    if (this.education.length > 0) {
      parts.push(this.education);
    }
    return parts.join(' · ');
  }
}
