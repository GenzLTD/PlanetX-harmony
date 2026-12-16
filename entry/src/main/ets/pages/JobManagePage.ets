/**
 * 职位编辑/发布 — 完整 CRUD 表单
 *
 * 对接后端端点:
 *   POST   /v1/job-posts           → 创建职位
 *   GET    /v1/job-posts           → 列表
 *   PUT    /v1/job-posts/:id       → 更新
 *   DELETE /v1/job-posts/:id       → 删除
 *
 * 按 HARMONY_FRONTEND_ALIGNMENT.md §3.8 规范实现
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { Res } from '../common/Res';

// ──── 类型定义 ────

interface JobPostItem {
  id: string;
  title: string;
  description?: string;
  requirements?: string[];
  location?: string;
  salary?: string;
  status: string;
  created_at: string;
}

interface JobPostListResponse {
  posts: JobPostItem[];
  total: number;
}

interface JobPostCreateRequest {
  title: string;
  description?: string;
  requirements?: string;
  location?: string;
  salary?: string;
}

interface CreateResponse {
  id: string;
  title: string;
  status: string;
}

@Entry
@Component
struct JobManagePage {
  @State isEditMode: boolean = false;
  @State jobId: string = '';
  @State posts: JobPostItem[] = [];

  // ── 表单字段 ──
  @State showForm: boolean = false;
  @State formTitle: string = '';
  @State formDescription: string = '';
  @State formRequirements: string = '';
  @State formLocation: string = '';
  @State formSalary: string = '';

  @State isLoading: boolean = true;
  @State isSaving: boolean = false;
  @State errorMsg: string = '';
  @State successMsg: string = '';

  private networkAdapter: INetworkAdapter | null = null;

  aboutToAppear(): void {
    const params = this.getUIContext().getRouter().getParams() as Record<string, Object>;
    // 如果传入 job_id 则是编辑模式
    if (params && params['job_id']) {
      this.jobId = params['job_id'] as string;
      this.isEditMode = true;
    }
    this.init();
  }

  async init(): Promise<void> {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    await this.loadPosts();
  }

  // ── 数据加载 ──

  async loadPosts(): Promise<void> {
    if (!this.networkAdapter) {
      this.isLoading = false;
      return;
    }

    this.isLoading = true;
    this.errorMsg = '';

    try {
      const paramsObj: Record<string, Object> = { 'page': 1 as Object, 'size': 50 as Object };
      const resp: ApiResponse<JobPostListResponse> =
        await this.networkAdapter.get<JobPostListResponse>('/v1/job-posts', paramsObj);

      if (resp.success && resp.data) {
        this.posts = resp.data.posts || [];
      } else {
        this.errorMsg = resp.error?.message || Res.get($r('app.string.jobmg_load_failed'));
      }
    } catch (_) {
      this.errorMsg = Res.get($r('app.string.jobmg_network_error'));
    } finally {
      this.isLoading = false;
    }
  }

  // ── 表单操作 ──

  openCreateForm(): void {
    this.isEditMode = false;
    this.jobId = '';
    this.formTitle = '';
    this.formDescription = '';
    this.formRequirements = '';
    this.formLocation = '';
    this.formSalary = '';
    this.successMsg = '';
    this.showForm = true;
  }

  openEditForm(post: JobPostItem): void {
    this.isEditMode = true;
    this.jobId = post.id;
    this.formTitle = post.title || '';
    this.formDescription = post.description || '';
    this.formRequirements = post.requirements ? post.requirements.join('\n') : '';
    this.formLocation = post.location || '';
    this.formSalary = post.salary || '';
    this.successMsg = '';
    this.showForm = true;
  }

  closeForm(): void {
    this.showForm = false;
  }

  async savePost(): Promise<void> {
    const title: string = this.formTitle.trim();
    if (!title) {
      this.errorMsg = Res.get($r('app.string.jobmg_title_required'));
      return;
    }

    if (!this.networkAdapter) {
      return;
    }

    this.isSaving = true;
    this.errorMsg = '';
    this.successMsg = '';

    const body: JobPostCreateRequest = {
      title: title,
      description: this.formDescription.trim() || undefined,
      requirements: this.formRequirements.trim() || undefined,
      location: this.formLocation.trim() || undefined,
      salary: this.formSalary.trim() || undefined,
    };

    try {
      let resp: ApiResponse<CreateResponse>;
      if (this.isEditMode && this.jobId) {
        resp = await this.networkAdapter.put<CreateResponse>(`/v1/job-posts/${this.jobId}`, body);
      } else {
        resp = await this.networkAdapter.post<CreateResponse>('/v1/job-posts', body);
      }

      if (resp.success) {
        this.successMsg = this.isEditMode ? Res.get($r('app.string.jobmg_updated')) : Res.get($r('app.string.jobmg_published'));
        this.showForm = false;
        await this.loadPosts();
      } else {
        this.errorMsg = resp.error?.message || Res.get($r('app.string.jobmg_save_failed'));
      }
    } catch (_) {
      this.errorMsg = Res.get($r('app.string.jobmg_network_error'));
    } finally {
      this.isSaving = false;
    }
  }

  async deletePost(postId: string): Promise<void> {
    if (!this.networkAdapter) {
      return;
    }

    try {
      const resp: ApiResponse<Object> = await this.networkAdapter.delete<Object>(`/v1/job-posts/${postId}`);
      if (resp.success) {
        this.posts = this.posts.filter((p: JobPostItem) => p.id !== postId);
        this.successMsg = Res.get($r('app.string.jobmg_deleted'));
      }
    } catch (_) {
      this.errorMsg = Res.get($r('app.string.jobmg_delete_failed'));
    }
  }

  // ── 导航 ──

  goBack(): void {
    this.getUIContext().getRouter().back();
  }

  goCandidates(post: JobPostItem): void {
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/CandidateListPage',
      params: { 'job_id': post.id as Object } as Record<string, Object>
    });
  }

  // ── 格式化 ──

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

  getStatusLabel(status: string): string {
    switch (status) {
      case 'active': return Res.get($r('app.string.jobmg_status_active'));
      case 'closed': return Res.get($r('app.string.jobmg_status_closed'));
      case 'draft': return Res.get($r('app.string.jobmg_status_draft'));
      default: return status;
    }
  }

  // ── 构建 ──

  build() {
    Column() {
      // 表单模式
      if (this.showForm) {
        this.buildForm()
      } else {
        this.buildList()
      }
    }
    .width('100%').height('100%').backgroundColor('#F3F4F6')
  }

  // ── 列表模式 ──

  @Builder
  buildList() {
    Column() {
      this.buildListHeader()

      if (this.successMsg) {
        Text(this.successMsg)
          .fontSize(13).fontColor('#10B981')
          .padding({ left: 16, right: 16, top: 4, bottom: 4 })
      }
      if (this.errorMsg) {
        Text(this.errorMsg)
          .fontSize(13).fontColor('#EF4444')
          .padding({ left: 16, right: 16, top: 4, bottom: 4 })
      }

      if (this.isLoading) {
        Column() {
          LoadingProgress().width(36).height(36).color($r('app.color.harmony_blue'))
          Text($r('app.string.jobmg_loading_list')).fontSize(14).fontColor('#9CA3AF').margin({ top: 12 })
        }
        .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.posts.length === 0) {
        Column() {
          Text('📋').fontSize(48)
          Text($r('app.string.jobmg_empty_title')).fontSize(16).fontColor('#374151').margin({ top: 8 })
          Text($r('app.string.jobmg_empty_hint')).fontSize(13).fontColor('#9CA3AF').margin({ top: 4 })
        }
        .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List() {
          ForEach(this.posts, (post: JobPostItem) => {
            ListItem() {
              this.buildPostCard(post)
            }
            .margin({ bottom: 12 })
          })
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 16, right: 16, top: 12 })
        .scrollBar(BarState.Off)
      }
    }
    .width('100%').height('100%')
  }

  @Builder
  buildListHeader() {
    Row() {
      Text($r('app.string.jobmg_back'))
        .fontSize(15).fontColor($r('app.color.harmony_blue'))
        .onClick(() => { this.goBack(); })
      Blank()
      Text($r('app.string.jobmg_title'))
        .fontSize(18).fontWeight(FontWeight.Bold).fontColor('#1F2937')
      Blank()
      Row().width(56)
    }
    .width('100%').height(48)
    .padding({ left: 16, right: 16 }).backgroundColor('#FFFFFF')
  }

  @Builder
  buildPostCard(post: JobPostItem) {
    Column() {
      Row() {
        Column() {
          Text(post.title)
            .fontSize(16).fontWeight(FontWeight.Medium).fontColor('#1F2937')

          Row() {
            Text(this.getStatusLabel(post.status))
              .fontSize(12).fontColor('#6B7280')

            if (post.location) {
              Text(' · ' + post.location)
                .fontSize(12).fontColor('#9CA3AF')
            }

            if (post.salary) {
              Text(' · ' + post.salary)
                .fontSize(12).fontColor('#9CA3AF')
            }
          }
          .margin({ top: 4 })

          Text(this.formatDate(post.created_at))
            .fontSize(11).fontColor('#9CA3AF').margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')

      // 操作按钮行
      Row() {
        Button($r('app.string.jobmg_btn_candidates'))
          .fontSize(13).fontColor($r('app.color.harmony_blue')).backgroundColor($r('app.color.harmony_blue_soft'))
          .borderRadius(8).height(32).width(64)
          .onClick(() => { this.goCandidates(post); })

        Button($r('app.string.jobmg_btn_edit'))
          .fontSize(13).fontColor('#F59E0B').backgroundColor('#FEF3C7')
          .borderRadius(8).height(32).width(64)
          .margin({ left: 8 })
          .onClick(() => { this.openEditForm(post); })

        Button($r('app.string.jobmg_btn_delete'))
          .fontSize(13).fontColor('#EF4444').backgroundColor('#FEE2E2')
          .borderRadius(8).height(32).width(64)
          .margin({ left: 8 })
          .onClick(() => { this.deletePost(post.id); })
      }
      .margin({ top: 14 })
      .width('100%')
      .justifyContent(FlexAlign.End)
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(14)
  }

  // ── 表单模式 ──

  @Builder
  buildForm() {
    Column() {
      // 表单头部
      Row() {
        Text($r('app.string.jobmg_cancel'))
          .fontSize(15).fontColor($r('app.color.harmony_blue'))
          .onClick(() => { this.closeForm(); })
        Blank()
        Text(this.isEditMode ? $r('app.string.jobmg_edit_title') : $r('app.string.jobmg_new_title'))
          .fontSize(18).fontWeight(FontWeight.Bold).fontColor('#1F2937')
        Blank()
        Row().width(56)
      }
      .width('100%').height(48).padding({ left: 16, right: 16 }).backgroundColor('#FFFFFF')

      if (this.errorMsg) {
        Text(this.errorMsg)
          .fontSize(13).fontColor('#EF4444')
          .padding({ left: 20, right: 20, top: 6, bottom: 6 })
          .width('100%').backgroundColor('#FEE2E2')
      }

      // 表单字段
      Scroll() {
        Column() {
          this.buildFormField($r('app.string.jobmg_label_title'), this.formTitle, (v: string) => { this.formTitle = v; })

          this.buildFormField($r('app.string.jobmg_label_location'), this.formLocation, (v: string) => { this.formLocation = v; })

          this.buildFormField($r('app.string.jobmg_label_salary'), this.formSalary, (v: string) => { this.formSalary = v; })

          // 描述（多行）
          this.buildTextareaField($r('app.string.jobmg_label_description'), this.formDescription, (v: string) => { this.formDescription = v; })

          // 要求（多行）
          this.buildTextareaField($r('app.string.jobmg_label_requirements'), this.formRequirements, (v: string) => { this.formRequirements = v; })
        }
        .padding({ left: 20, right: 20, top: 16, bottom: 30 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)

      // 保存按钮
      Row() {
        Button($r('app.string.jobmg_btn_save'))
          .fontSize(16).fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF').backgroundColor($r('app.color.harmony_blue'))
          .borderRadius(14).height(50)
          .layoutWeight(1)
          .enabled(!this.isSaving)
          .onClick(() => { this.savePost(); })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 12, bottom: 12 })
      .backgroundColor('#FFFFFF')
      .shadow({ radius: 8, color: '#00000008', offsetY: -2 })
    }
    .width('100%').height('100%')
  }

  @Builder
  buildFormField(label: Resource, value: string, onChange: (v: string) => void) {
    Column() {
      Text(label)
        .fontSize(14).fontColor('#6B7280').fontWeight(FontWeight.Medium)
        .width('100%').margin({ bottom: 6 })

      TextInput({ text: value, placeholder: Res.getf($r('app.string.jobmg_input_placeholder'), Res.get(label)) })
        .fontSize(15).height(44)
        .borderRadius(10).backgroundColor('#FFFFFF')
        .border({ width: 1, color: '#E5E7EB' })
        .padding({ left: 14, right: 14 })
        .onChange(onChange)
    }
    .width('100%').margin({ bottom: 16 })
  }

  @Builder
  buildTextareaField(label: Resource, value: string, onChange: (v: string) => void) {
    Column() {
      Text(label)
        .fontSize(14).fontColor('#6B7280').fontWeight(FontWeight.Medium)
        .width('100%').margin({ bottom: 6 })

      TextArea({ text: value, placeholder: Res.getf($r('app.string.jobmg_input_placeholder'), Res.get(label)) })
        .fontSize(15).height(100)
        .borderRadius(10).backgroundColor('#FFFFFF')
        .border({ width: 1, color: '#E5E7EB' })
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .onChange(onChange)
    }
    .width('100%').margin({ bottom: 16 })
  }
}
