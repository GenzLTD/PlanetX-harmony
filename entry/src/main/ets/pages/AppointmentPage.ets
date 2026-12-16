/**
 * 参会预约页（对标 692）
 *
 * GET  /v1/appointments/sessions  → 场次/时段/容量/剩余/截止（满员/截止不可选）
 * POST /v1/appointments           → 报名（UNIQUE 防重复、容量/截止校验）
 * GET  /v1/appointments/mine      → 已预约态展示
 *
 * 参会人员类别单选（求职者/工作人员，字段动态切换）；
 * 必填 * 标注 + 格式校验定位提示；提交成功与已预约态展示。
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { EmptyState } from '../components/EmptyState';
import { APPOINTMENTS } from '../shared-core/api/endpoints';

// ── 后端原始响应（宽松可选字段，页面负责归一化） ──

interface SessionRaw {
  id?: string;
  venue?: string;
  date?: string;
  time_slot?: string;
  capacity?: number;
  booked_count?: number;
  remaining?: number;
  deadline?: string;
  status?: string;
  full?: boolean;
  closed?: boolean;
}

interface SessionsRawResp {
  sessions?: SessionRaw[];
  total?: number;
}

interface AppointmentRawResp {
  already_booked?: boolean;
  appointment?: MineRecordRaw;
}

interface MineRecordRaw {
  id?: string;
  role?: string;
  phone?: string;
  name?: string;
  id_type?: string;
  id_number?: string;
  city?: string;
  university?: string;
  education?: string;
  major?: string;
  session_id?: string;
  submitted_at?: string;
  session_date?: string;
  session_time_slot?: string;
  session_venue?: string;
}

interface MineRawResp {
  appointments?: MineRecordRaw[];
  total?: number;
}

// ── 页内行模型 ──

interface SessionRow {
  id: string;
  label: string;
  remaining: number;
  full: boolean;
  closed: boolean;
}

/** 已预约记录（归一化，详情弹窗展示用） */
interface MineRecord {
  role: string;
  name: string;
  sessionLabel: string;
  venue: string;
  submittedAt: string;
}

// ── 请求体 ──

interface AppointmentBody {
  role: string;
  phone: string;
  name: string;
  id_type: string;
  id_number: string;
  city: string;
  university: string;
  education: string;
  major: string;
  session_id: string;
}

@Entry
@Component
struct AppointmentPage {
  @State isLoggedIn: boolean = true;
  @State isLoading: boolean = true;
  @State errorMsg: string = '';
  @State isSubmitting: boolean = false;
  // 表单
  @State role: string = 'candidate';
  @State phone: string = '';
  @State name: string = '';
  @State idType: string = '';
  @State idNumber: string = '';
  @State city: string = '';
  @State university: string = '';
  @State education: string = '';
  @State major: string = '';
  @State selectedSessionId: string = '';
  // 场次与已预约态
  @State sessions: SessionRow[] = [];
  @State booked: boolean = false;
  @State bookedLabel: string = '';
  @State mineRecord: MineRecord | null = null;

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
    this.loadAll();
  }

  async loadAll(): Promise<void> {
    if (this.networkAdapter === null) {
      this.errorMsg = Res.get($r('app.string.jf_load_fail'));
      this.isLoading = false;
      return;
    }
    this.isLoading = true;
    this.errorMsg = '';
    const sessionsTask: Promise<void> = this.loadSessions();
    const mineTask: Promise<void> = this.loadMine();
    await sessionsTask;
    await mineTask;
    this.isLoading = false;
  }

  // ==================== 数据加载 ====================

  async loadSessions(): Promise<void> {
    if (this.networkAdapter === null) {
      return;
    }
    try {
      const resp: ApiResponse<SessionsRawResp> =
        await this.networkAdapter.get<SessionsRawResp>(APPOINTMENTS.SESSIONS);
      if (resp.success && resp.data && resp.data.sessions) {
        const rows: SessionRow[] = [];
        const rawList: SessionRaw[] = resp.data.sessions;
        for (let i = 0; i < rawList.length; i++) {
          const s: SessionRaw = rawList[i];
          const date: string = s.date ? s.date : '';
          const slot: string = s.time_slot ? s.time_slot : '';
          const remaining: number = s.remaining ? s.remaining : 0;
          const full: boolean = s.full === true || remaining <= 0;
          const closed: boolean = s.closed === true || (s.status ? s.status !== 'open' : false);
          rows.push({
            id: s.id ? s.id : '',
            label: date + ' ' + slot,
            remaining: remaining,
            full: full,
            closed: closed
          });
        }
        this.sessions = rows;
      } else {
        this.sessions = [];
      }
    } catch (e) {
      this.sessions = [];
    }
  }

  async loadMine(): Promise<void> {
    if (this.networkAdapter === null) {
      return;
    }
    try {
      const resp: ApiResponse<MineRawResp> =
        await this.networkAdapter.get<MineRawResp>(APPOINTMENTS.MINE);
      if (resp.success && resp.data && resp.data.appointments && resp.data.appointments.length > 0) {
        const first: MineRecordRaw = resp.data.appointments[0];
        this.booked = true;
        this.bookedLabel = (first.session_date ? first.session_date : '') + ' ' +
          (first.session_time_slot ? first.session_time_slot : '');
        this.mineRecord = this.normalizeMine(first);
      } else {
        this.booked = false;
        this.bookedLabel = '';
        this.mineRecord = null;
      }
    } catch (e) {
      // 已预约态读取失败不阻断预约表单
      this.booked = false;
      this.bookedLabel = '';
      this.mineRecord = null;
    }
  }

  /** 后端预约记录 → 页内展示模型 */
  private normalizeMine(raw: MineRecordRaw): MineRecord {
    return {
      role: raw.role ? raw.role : 'candidate',
      name: raw.name ? raw.name : '',
      sessionLabel: (raw.session_date ? raw.session_date : '') + ' ' +
        (raw.session_time_slot ? raw.session_time_slot : ''),
      venue: raw.session_venue ? raw.session_venue : '',
      submittedAt: raw.submitted_at ? raw.submitted_at : ''
    };
  }

  // ==================== 校验（必填 * 定位提示） ====================

  private requireField(label: string, value: string): boolean {
    if (value.trim().length === 0) {
      this.getUIContext().getPromptAction().showToast({
        message: Res.getf($r('app.string.jf_appointment_required'), label),
        duration: 2000
      });
      return false;
    }
    return true;
  }

  // ==================== 提交 ====================

  async submit(): Promise<void> {
    if (this.networkAdapter === null || this.isSubmitting) {
      return;
    }
    // 手机号格式校验
    if (!this.requireField(Res.get($r('app.string.jf_label_phone')), this.phone)) {
      return;
    }
    if (!/^\d{11}$/.test(this.phone.trim())) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_phone_invalid')), duration: 2000 });
      return;
    }
    if (!this.requireField(Res.get($r('app.string.jf_field_name')), this.name)) {
      return;
    }
    if (!this.requireField(Res.get($r('app.string.jf_field_id_type')), this.idType)) {
      return;
    }
    if (!this.requireField(Res.get($r('app.string.jf_field_id_number')), this.idNumber)) {
      return;
    }
    if (!this.requireField(Res.get($r('app.string.jf_field_live_city')), this.city)) {
      return;
    }
    // 求职者需高校信息；工作人员字段动态隐藏
    if (this.role === 'candidate') {
      if (!this.requireField(Res.get($r('app.string.jf_field_university')), this.university)) {
        return;
      }
      if (!this.requireField(Res.get($r('app.string.jf_field_major')), this.major)) {
        return;
      }
    }
    if (!this.requireField(Res.get($r('app.string.jf_field_degree')), this.education)) {
      return;
    }
    if (!this.requireField(Res.get($r('app.string.jf_field_session')), this.selectedSessionId)) {
      return;
    }

    this.isSubmitting = true;
    const body: AppointmentBody = {
      role: this.role,
      phone: this.phone.trim(),
      name: this.name.trim(),
      id_type: this.idType,
      id_number: this.idNumber.trim(),
      city: this.city.trim(),
      university: this.role === 'candidate' ? this.university.trim() : '',
      education: this.education,
      major: this.role === 'candidate' ? this.major.trim() : '',
      session_id: this.selectedSessionId
    };
    try {
      const resp: ApiResponse<AppointmentRawResp> =
        await this.networkAdapter.post<AppointmentRawResp>(APPOINTMENTS.BOOK, body);
      if (resp.success) {
        this.booked = true;
        // POST 201 响应携带完整预约记录，直接归一化供详情弹窗使用
        const appt: MineRecordRaw | undefined = resp.data ? resp.data.appointment : undefined;
        if (appt !== undefined) {
          const rec: MineRecord = this.normalizeMine(appt);
          this.mineRecord = rec;
          this.bookedLabel = rec.sessionLabel;
        } else {
          let label: string = '';
          for (let i = 0; i < this.sessions.length; i++) {
            if (this.sessions[i].id === this.selectedSessionId) {
              label = this.sessions[i].label;
              break;
            }
          }
          this.bookedLabel = label;
        }
        this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_appointment_ok')), duration: 2000 });
      } else {
        const errCode: string = resp.error ? resp.error.code : '';
        if (errCode === 'already_booked') {
          this.booked = true;
          this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_appointment_dup')), duration: 2500 });
          this.loadMine();
        } else if (errCode === 'session_full') {
          this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_session_full')), duration: 2500 });
          this.loadSessions();
        } else if (errCode === 'session_closed') {
          this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_session_closed')), duration: 2500 });
          this.loadSessions();
        } else {
          const errMsg: string = resp.error ? resp.error.message : '';
          this.getUIContext().getPromptAction().showToast({
            message: errMsg.length > 0 ? errMsg : Res.get($r('app.string.jf_load_fail')),
            duration: 2500
          });
        }
      }
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_load_fail')), duration: 2500 });
    } finally {
      this.isSubmitting = false;
    }
  }

  // ==================== 选择器 ====================

  /** 证件类型选择（TextPicker：身份证 / 护照 / 港澳台居民居住证） */
  pickIdType(): void {
    const options: string[] = [
      Res.get($r('app.string.jf_id_type_id')),
      Res.get($r('app.string.jf_id_type_passport')),
      Res.get($r('app.string.jf_id_type_hmt'))
    ];
    this.getUIContext().showTextPickerDialog({
      range: options,
      selected: 0,
      onAccept: (value: TextPickerResult) => {
        const idx: number = value.index ? Number(value.index) : 0;
        this.idType = options[idx];
      }
    });
  }

  /** 学历选择 */
  pickEducation(): void {
    const options: string[] = [
      Res.get($r('app.string.jf_degree_phd')),
      Res.get($r('app.string.jf_degree_master')),
      Res.get($r('app.string.jf_degree_bachelor')),
      Res.get($r('app.string.jf_degree_associate')),
      Res.get($r('app.string.jf_degree_other'))
    ];
    this.getUIContext().showTextPickerDialog({
      range: options,
      selected: 2,
      onAccept: (value: TextPickerResult) => {
        const idx: number = value.index ? Number(value.index) : 0;
        this.education = options[idx];
      }
    });
  }

  // ==================== 已预约详情 ====================

  /** 已预约态点击卡片：弹窗展示预约详情（对应文案「点击可查看」） */
  private showMineDetail(): void {
    const rec: MineRecord | null = this.mineRecord;
    if (rec === null) {
      return;
    }
    const roleLabel: string = rec.role === 'staff'
      ? Res.get($r('app.string.jf_role_staff'))
      : Res.get($r('app.string.jf_role_candidate'));
    const lines: string[] = [
      Res.getf($r('app.string.jf_detail_role'), roleLabel),
      Res.getf($r('app.string.jf_detail_name'), rec.name),
      Res.getf($r('app.string.jf_detail_session'), rec.sessionLabel),
      Res.getf($r('app.string.jf_detail_venue'), rec.venue),
      Res.getf($r('app.string.jf_detail_submitted_at'), rec.submittedAt)
    ];
    this.getUIContext().showAlertDialog({
      title: Res.get($r('app.string.jf_appointment_detail_title')),
      message: lines.join('\n'),
      confirm: {
        value: Res.get($r('app.string.jf_btn_confirm')),
        action: (): void => {
        }
      }
    });
  }

  // ==================== 导航 ====================

  goBack(): void {
    this.getUIContext().getRouter().back();
  }

  goLogin(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
  }

  // ==================== 通用 Builder ====================

  @Builder
  fieldLabel(labelText: string) {
    Row({ space: 2 }) {
      Text(labelText)
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextSecondary)
      Text('*')
        .fontSize(Typography.FontCaption)
        .fontColor('#E84026')
    }
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  textInputField(labelText: string, hintText: string, value: string, inputType: InputType,
    onChange: (v: string) => void) {
    Column({ space: Spacing.SpaceXS }) {
      this.fieldLabel(labelText)
      TextInput({ text: value, placeholder: hintText })
        .type(inputType)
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

  /**
   * 证件类型字段：直接读取 this.idType（@Builder 直访状态变量是响应式的；
   * 走按值传参 @Builder 时 TextPickerDialog onAccept 后 UI 不刷新）
   */
  @Builder
  idTypeField() {
    Column({ space: Spacing.SpaceXS }) {
      this.fieldLabel(Res.get($r('app.string.jf_field_id_type')))
      Row() {
        Text(this.idType.length > 0 ? this.idType : Res.get($r('app.string.jf_field_id_type_hint')))
          .fontSize(Typography.FontBody)
          .fontColor(this.idType.length > 0 ? Colors.TextPrimary : Colors.TextTertiary)
          .layoutWeight(1)
        Text('⌄')
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextTertiary)
      }
      .height(Spacing.InputHeight)
      .width('100%')
      .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
      .backgroundColor(Colors.BgPage)
      .borderRadius(Spacing.RadiusMD)
      .onClick(() => {
        this.pickIdType();
      })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** 学历字段：直接读取 this.education（同 idTypeField 响应式原因） */
  @Builder
  educationField() {
    Column({ space: Spacing.SpaceXS }) {
      this.fieldLabel(Res.get($r('app.string.jf_field_degree')))
      Row() {
        Text(this.education.length > 0 ? this.education : Res.get($r('app.string.jf_field_degree_hint')))
          .fontSize(Typography.FontBody)
          .fontColor(this.education.length > 0 ? Colors.TextPrimary : Colors.TextTertiary)
          .layoutWeight(1)
        Text('⌄')
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextTertiary)
      }
      .height(Spacing.InputHeight)
      .width('100%')
      .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
      .backgroundColor(Colors.BgPage)
      .borderRadius(Spacing.RadiusMD)
      .onClick(() => {
        this.pickEducation();
      })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  // ==================== 构建 ====================

  build() {
    Column() {
      // ── 顶部标题：参会预约 ──
      Row() {
        Text('‹')
          .fontSize(26)
          .fontColor(Colors.TextPrimary)
          .onClick(() => {
            this.goBack();
          })
        Text($r('app.string.jf_appointment_title'))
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
            iconText: '📅',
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
      } else if (this.booked) {
        // ── 提交成功 / 已预约态 ──
        Column() {
          Text('✅')
            .fontSize(56)
          Text($r('app.string.jf_appointment_mine'))
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .margin({ top: Spacing.SpaceMD })
          Text(this.bookedLabel)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextSecondary)
            .margin({ top: Spacing.SpaceSM })
          Text($r('app.string.jf_back'))
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightMedium)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.HarmonyBlue)
            .borderRadius(Spacing.RadiusCapsule)
            .height(Spacing.ButtonHeight)
            .width('60%')
            .textAlign(TextAlign.Center)
            .margin({ top: Spacing.SpaceXL })
            .onClick(() => {
              this.goBack();
            })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
        .onClick(() => {
          this.showMineDetail();
        })
      } else {
        Scroll() {
          Column() {
            // ── 活动横幅：百万英才汇南粤 · 2026.12 ──
            Column() {
              Text($r('app.string.jf_appointment_banner_title'))
                .fontSize(Typography.FontSubtitle)
                .fontWeight(Typography.WeightBold)
                .fontColor(Colors.TextInverse)
              Text($r('app.string.jf_appointment_banner_sub'))
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.TextInverse)
                .margin({ top: Spacing.SpaceXS })
            }
            .width('100%')
            .padding({ top: Spacing.SpaceLG, bottom: Spacing.SpaceLG })
            .alignItems(HorizontalAlign.Center)
            .borderRadius(Spacing.RadiusLG)
            .linearGradient({
              angle: 135,
              colors: [[Colors.HarmonyBlue, 0], ['#0054D3', 1]]
            })

            // ── 参会人员类别 ──
            Column() {
              Text($r('app.string.jf_role_label'))
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.TextSecondary)
                .width('100%')
              Row({ space: Spacing.SpaceLG }) {
                Row({ space: Spacing.SpaceXS }) {
                  Radio({ value: 'candidate', group: 'role' })
                    .checked(this.role === 'candidate')
                    .onChange((checked: boolean) => {
                      if (checked) {
                        this.role = 'candidate';
                      }
                    })
                  Text($r('app.string.jf_role_candidate'))
                    .fontSize(Typography.FontBody)
                    .fontColor(Colors.TextPrimary)
                }
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  this.role = 'candidate';
                })

                Row({ space: Spacing.SpaceXS }) {
                  Radio({ value: 'staff', group: 'role' })
                    .checked(this.role === 'staff')
                    .onChange((checked: boolean) => {
                      if (checked) {
                        this.role = 'staff';
                      }
                    })
                  Text($r('app.string.jf_role_staff'))
                    .fontSize(Typography.FontBody)
                    .fontColor(Colors.TextPrimary)
                }
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  this.role = 'staff';
                })
              }
              .margin({ top: Spacing.SpaceSM })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding(Spacing.SpaceMD)
            .backgroundColor(Colors.BgCard)
            .borderRadius(Spacing.RadiusLG)
            .margin({ top: Spacing.SpaceMD })

            // ── 报名表单 ──
            Column({ space: Spacing.SpaceMD }) {
              this.textInputField(Res.get($r('app.string.jf_label_phone')),
                Res.get($r('app.string.jf_field_phone_hint')), this.phone, InputType.PhoneNumber,
                (v: string): void => {
                  this.phone = v;
                })

              this.textInputField(Res.get($r('app.string.jf_field_name')),
                Res.get($r('app.string.jf_field_name_hint')), this.name, InputType.Normal,
                (v: string): void => {
                  this.name = v;
                })

              this.idTypeField()

              this.textInputField(Res.get($r('app.string.jf_field_id_number')),
                Res.get($r('app.string.jf_field_id_number_hint')), this.idNumber, InputType.Normal,
                (v: string): void => {
                  this.idNumber = v;
                })

              this.textInputField(Res.get($r('app.string.jf_field_live_city')),
                Res.get($r('app.string.jf_field_live_city_hint')), this.city, InputType.Normal,
                (v: string): void => {
                  this.city = v;
                })

              if (this.role === 'candidate') {
                this.textInputField(Res.get($r('app.string.jf_field_university')),
                  Res.get($r('app.string.jf_field_university_hint')), this.university, InputType.Normal,
                  (v: string): void => {
                    this.university = v;
                  })
              }

              this.educationField()

              if (this.role === 'candidate') {
                this.textInputField(Res.get($r('app.string.jf_field_major')),
                  Res.get($r('app.string.jf_field_major_hint')), this.major, InputType.Normal,
                  (v: string): void => {
                    this.major = v;
                  })
              }

              // ── 预约时间：场次/时段选择（满员/截止不可选） ──
              Column({ space: Spacing.SpaceXS }) {
                this.fieldLabel(Res.get($r('app.string.jf_field_session')))
                ForEach(this.sessions, (s: SessionRow) => {
                  Row() {
                    Text(s.label)
                      .fontSize(Typography.FontBody)
                      .fontColor(s.full || s.closed ? Colors.TextTertiary : Colors.TextPrimary)
                      .layoutWeight(1)
                    if (s.closed) {
                      Text($r('app.string.jf_session_closed'))
                        .fontSize(Typography.FontSmall)
                        .fontColor(Colors.TextTertiary)
                    } else if (s.full) {
                      Text($r('app.string.jf_session_full'))
                        .fontSize(Typography.FontSmall)
                        .fontColor(Colors.TextTertiary)
                    } else {
                      Text(this.selectedSessionId === s.id ? '✓' : s.remaining.toString())
                        .fontSize(Typography.FontCaption)
                        .fontColor(this.selectedSessionId === s.id ? Colors.HarmonyBlue : Colors.TextTertiary)
                    }
                  }
                  .width('100%')
                  .height(44)
                  .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
                  .backgroundColor(this.selectedSessionId === s.id && !s.full && !s.closed
                    ? Colors.TagBlueBg : Colors.BgPage)
                  .borderRadius(Spacing.RadiusMD)
                  .border({
                    width: this.selectedSessionId === s.id && !s.full && !s.closed ? 1 : 0,
                    color: Colors.HarmonyBlue
                  })
                  .margin({ bottom: Spacing.SpaceXS })
                  .opacity(s.full || s.closed ? 0.5 : 1)
                  .onClick(() => {
                    if (!s.full && !s.closed) {
                      this.selectedSessionId = s.id;
                    }
                  })
                }, (s: SessionRow) => s.id)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding(Spacing.SpaceMD)
            .backgroundColor(Colors.BgCard)
            .borderRadius(Spacing.RadiusLG)
            .margin({ top: Spacing.SpaceMD })

            // ── 提交 ──
            Text(this.isSubmitting ? Res.get($r('app.string.home_loading')) : Res.get($r('app.string.jf_submit')))
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextInverse)
              .backgroundColor(Colors.HarmonyBlue)
              .borderRadius(Spacing.RadiusCapsule)
              .height(Spacing.ButtonHeight)
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: Spacing.SpaceLG, bottom: Spacing.SpaceXL })
              .onClick(() => {
                this.submit();
              })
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
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }
}
