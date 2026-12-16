/**
 * 星海答题 — 服务端答题游戏（HarmonyOS 元服务答题）
 *
 * 全链路走后端会话：POST /v1/game/start 建会话拿服务端题目（含 question_id），
 * 每题 POST /v1/game/answer 提交 { session_id, question_id, option_ids }，
 * 完成后 GET /v1/game/result 结算，GET /v1/game/history 展示历史。
 */


import { Res } from '../common/Res';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import { GameApi } from '../shared-core/api/gameApi';
import type { QuizQuestion, QuizOption, QuizResultResponse, QuizHistoryItem, QuizAnswerResponse } from '../shared-core/types/game';
import { Colors, Spacing, Typography } from '../theme';

@Entry
@Component
struct QuizGamePage {
  private gameApi: GameApi | null = null;

  // ── 模式：idle（开始+历史）| question（答题）| result（结算）──
  @State mode: string = 'idle';

  // ── 会话状态 ──
  @State sessionId: string = '';
  @State questions: QuizQuestion[] = [];
  @State totalQuestions: number = 0;
  @State currentIndex: number = 0;
  @State currentQuestion: QuizQuestion | null = null;
  @State selectedOptionId: string = '';
  @State answering: boolean = false;
  @State starting: boolean = false;

  // ── 上一题反馈 ──
  @State lastAnswer: QuizAnswerResponse | null = null;
  @State sessionScore: number = 0;

  // ── 结算 ──
  @State result: QuizResultResponse | null = null;
  @State resultLoading: boolean = false;

  // ── 历史 ──
  @State history: QuizHistoryItem[] = [];
  @State historyLoading: boolean = true;

  aboutToAppear(): void {
    try {
      const adapters = PlatformAdapterFactory.getAdapters();
      this.gameApi = new GameApi(adapters.network);
    } catch (_) {
      // 离线模式
    }
    this.loadHistory();
  }

  // ── 历史加载 ──

  private loadHistory(): void {
    if (this.gameApi === null) {
      this.historyLoading = false;
      return;
    }
    this.historyLoading = true;
    this.gameApi.getQuizHistory().then((resp) => {
      if (resp.success && resp.data) {
        this.history = resp.data.sessions;
      }
      this.historyLoading = false;
    }).catch(() => {
      this.historyLoading = false;
    });
  }

  // ── 开始答题（服务端建会话）──

  private startSession(): void {
    if (this.gameApi === null) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.quizgame_offline') });
      return;
    }
    this.starting = true;
    this.gameApi.startQuiz().then((resp) => {
      this.starting = false;
      if (!resp.success || !resp.data) {
        this.getUIContext().getPromptAction().showToast({ message: resp.error?.message || Res.get($r('app.string.quizgame_start_fail_retry')) });
        return;
      }
      this.sessionId = resp.data.session_id;
      this.questions = resp.data.questions;
      this.totalQuestions = resp.data.total;
      this.currentIndex = 0;
      this.currentQuestion = resp.data.questions.length > 0 ? resp.data.questions[0] : null;
      this.selectedOptionId = '';
      this.lastAnswer = null;
      this.sessionScore = 0;
      this.result = null;
      this.mode = 'question';
    }).catch(() => {
      this.starting = false;
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.quizgame_network_error') });
    });
  }

  // ── 提交答案 ──

  private submitAnswer(): void {
    if (this.gameApi === null || this.currentQuestion === null || this.selectedOptionId.length === 0 || this.answering) {
      return;
    }
    this.answering = true;
    this.gameApi.answerQuiz(this.sessionId, this.currentQuestion.id, [this.selectedOptionId]).then((resp) => {
      this.answering = false;
      if (!resp.success || !resp.data) {
        this.getUIContext().getPromptAction().showToast({ message: resp.error?.message || Res.get($r('app.string.quizgame_submit_fail_retry')) });
        return;
      }
      const answer: QuizAnswerResponse = resp.data;
      this.lastAnswer = answer;
      this.sessionScore += answer.score;
    }).catch(() => {
      this.answering = false;
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.quizgame_network_error') });
    });
  }

  // ── 下一题 / 查看结果 ──

  private goNext(): void {
    const answer: QuizAnswerResponse | null = this.lastAnswer;
    if (answer === null) {
      return;
    }
    if (answer.completed) {
      this.finishSession();
      return;
    }
    const nextQ: QuizQuestion | undefined = answer.next_question;
    if (nextQ) {
      this.currentIndex += 1;
      this.currentQuestion = nextQ;
      this.selectedOptionId = '';
      this.lastAnswer = null;
    } else {
      // 无下一题兜底：直接结算
      this.finishSession();
    }
  }

  private finishSession(): void {
    if (this.gameApi === null) {
      return;
    }
    this.resultLoading = true;
    this.gameApi.getQuizResult(this.sessionId).then((resp) => {
      this.resultLoading = false;
      if (!resp.success || !resp.data) {
        this.getUIContext().getPromptAction().showToast({ message: resp.error?.message || Res.get($r('app.string.quizgame_result_fail')) });
        return;
      }
      this.result = resp.data;
      this.mode = 'result';
      this.loadHistory();
    }).catch(() => {
      this.resultLoading = false;
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.quizgame_network_error') });
    });
  }

  private goBack(): void {
    this.getUIContext().getRouter().back();
  }

  /** 选项序号字母 */
  private getOptionLabel(idx: number): string {
    const letters: string[] = ['A', 'B', 'C', 'D', 'E', 'F'];
    return letters[idx] ?? '?';
  }

  /** ISO 日期 → YYYY-MM-DD */
  private formatDate(iso: string): string {
    return iso.length >= 10 ? iso.substring(0, 10) : iso;
  }

  build() {
    Column() {
      // 顶部导航
      Row() {
        Text($r('app.string.quizgame_back'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextSecondary)
          .onClick(() => {
            this.goBack();
          })
        Blank()
        Text($r('app.string.quizgame_title'))
          .fontSize(Typography.FontTitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
        Blank()
        Text(' ')
          .fontSize(Typography.FontBody)
      }
      .width('100%')
      .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD, bottom: Spacing.SpaceSM })

      if (this.mode === 'idle') {
        this.buildIdle()
      } else if (this.mode === 'question') {
        this.buildQuestion()
      } else {
        this.buildResult()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  // ── 首屏：开始答题 + 历史 ──

  @Builder
  buildIdle() {
    Scroll() {
      Column() {
        // 开始卡片
        Column() {
          Text('🧠')
            .fontSize(48)
          Text($r('app.string.quizgame_challenge_title'))
            .fontSize(Typography.FontSubtitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .margin({ top: Spacing.SpaceSM })
          Text($r('app.string.quizgame_challenge_desc'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: 4 })

          Button(this.starting ? $r('app.string.quizgame_starting') : $r('app.string.quizgame_start'))
            .width('100%')
            .height(Spacing.ButtonHeight)
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.HarmonyBlue)
            .borderRadius(Spacing.RadiusCapsule)
            .margin({ top: Spacing.SpaceML })
            .enabled(!this.starting)
            .onClick(() => {
              this.startSession();
            })
        }
        .width('100%')
        .padding(Spacing.SpaceML)
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusXL)
        .shadow({ radius: 16, color: '#0F182431', offsetX: 0, offsetY: 4 })
        .alignItems(HorizontalAlign.Center)
        .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD })

        // 历史记录
        Column() {
          Text($r('app.string.quizgame_history_title'))
            .fontSize(Typography.FontSubtitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)

          if (this.historyLoading) {
            Column() {
              LoadingProgress()
                .size({ width: 28, height: 28 })
                .color(Colors.HarmonyBlue)
            }
            .width('100%')
            .padding({ top: Spacing.SpaceML, bottom: Spacing.SpaceML })
            .alignItems(HorizontalAlign.Center)
          } else if (this.history.length === 0) {
            Text($r('app.string.quizgame_history_empty'))
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextTertiary)
              .margin({ top: Spacing.SpaceML, bottom: Spacing.SpaceML })
          } else {
            ForEach(this.history, (item: QuizHistoryItem) => {
              Row() {
                Column() {
                  Text(`${item.result_type.length > 0 ? item.result_type : Res.get($r('app.string.quizgame_completed'))}`)
                    .fontSize(Typography.FontBody)
                    .fontWeight(Typography.WeightBold)
                    .fontColor(Colors.TextPrimary)
                  Text(this.formatDate(item.created_at))
                    .fontSize(Typography.FontSmall)
                    .fontColor(Colors.TextTertiary)
                    .margin({ top: 2 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Text(Res.getf($r('app.string.quizgame_history_score'), item.correct_count.toString(), item.total_questions.toString(), item.total_score.toString()))
                  .fontSize(Typography.FontCaption)
                  .fontColor(Colors.TextSecondary)
              }
              .width('100%')
              .padding({ top: Spacing.SpaceMD, bottom: Spacing.SpaceMD })
              .border({ width: { bottom: 1 }, color: Colors.Divider })
            }, (item: QuizHistoryItem): string => item.id)
          }
        }
        .width('100%')
        .padding(Spacing.SpaceML)
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusXL)
        .shadow({ radius: 16, color: '#0F182431', offsetX: 0, offsetY: 4 })
        .alignItems(HorizontalAlign.Start)
        .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD, bottom: Spacing.SpaceXL })
      }
      .width('100%')
    }
    .layoutWeight(1)
    .width('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  // ── 答题中 ──

  @Builder
  buildQuestion() {
    Scroll() {
      Column() {
        // 进度
        Row() {
          Text(Res.getf($r('app.string.quizgame_progress'), (this.currentIndex + 1).toString(), this.totalQuestions.toString()))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
          Blank()
          Text(Res.getf($r('app.string.quizgame_current_score'), this.sessionScore.toString()))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.HarmonyBlue)
        }
        .width('100%')
        .margin({ bottom: Spacing.SpaceSM })

        Progress({ value: this.currentIndex + (this.lastAnswer !== null ? 1 : 0), total: this.totalQuestions, type: ProgressType.Linear })
          .width('100%')
          .height(6)
          .color(Colors.HarmonyBlue)
          .backgroundColor(Colors.BgTertiary)
          .borderRadius(3)
          .margin({ bottom: Spacing.SpaceML })

        // 题目卡
        Column() {
          if (this.currentQuestion !== null) {
            Text(this.currentQuestion.text)
              .fontSize(Typography.FontTitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
              .lineHeight(26)
              .width('100%')

            Column({ space: 10 }) {
              ForEach(this.currentQuestion.options,
                (opt: QuizOption, idx: number) => {
                  Row() {
                    Text(this.getOptionLabel(idx))
                      .fontSize(Typography.FontBody)
                      .fontWeight(Typography.WeightBold)
                      .fontColor(this.selectedOptionId === opt.id ? Colors.TextInverse : Colors.TextSecondary)
                      .width(28)
                      .height(28)
                      .textAlign(TextAlign.Center)
                      .backgroundColor(this.selectedOptionId === opt.id ? Colors.HarmonyBlue : Colors.BgTertiary)
                      .borderRadius(14)

                    Text(opt.text)
                      .fontSize(Typography.FontBody)
                      .fontColor(Colors.TextPrimary)
                      .layoutWeight(1)
                      .margin({ left: Spacing.SpaceMD })
                  }
                  .width('100%')
                  .padding({ top: 10, bottom: 10, left: 12, right: 12 })
                  .borderRadius(Spacing.RadiusLG)
                  .backgroundColor(this.selectedOptionId === opt.id ? Colors.HarmonyBlueSoft : Colors.BgSurface)
                  .border({
                    width: this.selectedOptionId === opt.id ? 1.5 : 1,
                    color: this.selectedOptionId === opt.id ? Colors.HarmonyBlue : Colors.Divider
                  })
                  .opacity(this.lastAnswer !== null ? 0.6 : 1)
                  .onClick(() => {
                    if (this.lastAnswer === null && !this.answering) {
                      this.selectedOptionId = opt.id;
                    }
                  })
                },
                (opt: QuizOption): string => opt.id)
            }
            .width('100%')
            .margin({ top: Spacing.SpaceML })
          }
        }
        .width('100%')
        .padding(Spacing.SpaceML)
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusXL)
        .shadow({ radius: 16, color: '#0F182431', offsetX: 0, offsetY: 4 })

        // 答题反馈
        if (this.lastAnswer !== null) {
          Column() {
            Text(this.lastAnswer.correct ? Res.getf($r('app.string.quizgame_answer_correct'), this.lastAnswer.score.toString()) : Res.getf($r('app.string.quizgame_answer_wrong'), this.lastAnswer.score.toString()))
              .fontSize(Typography.FontSubtitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(this.lastAnswer.correct ? Colors.Success : Colors.Danger)
            Text(this.lastAnswer.explanation)
              .fontSize(Typography.FontBody)
              .fontColor(Colors.TextSecondary)
              .margin({ top: Spacing.SpaceSM })
          }
          .width('100%')
          .padding(Spacing.SpaceML)
          .backgroundColor(Colors.BgCard)
          .borderRadius(Spacing.RadiusXL)
          .border({ width: 1, color: this.lastAnswer.correct ? Colors.Success : Colors.Danger })
          .alignItems(HorizontalAlign.Start)
          .margin({ top: Spacing.SpaceMD })
        }

        // 提交 / 下一题
        Button(this.getActionButtonLabel())
          .width('100%')
          .height(Spacing.ButtonHeight)
          .fontSize(Typography.FontTitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextInverse)
          .backgroundColor(Colors.HarmonyBlue)
          .borderRadius(Spacing.RadiusCapsule)
          .enabled(this.getActionButtonEnabled())
          .opacity(this.getActionButtonEnabled() ? 1 : 0.5)
          .margin({ top: Spacing.SpaceML, bottom: Spacing.SpaceXL })
          .onClick(() => {
            if (this.lastAnswer === null) {
              this.submitAnswer();
            } else {
              this.goNext();
            }
          })
      }
      .width('100%')
      .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
    }
    .layoutWeight(1)
    .width('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  private getActionButtonLabel(): ResourceStr {
    if (this.answering || this.resultLoading) {
      return $r('app.string.quizgame_submitting');
    }
    if (this.lastAnswer === null) {
      return $r('app.string.quizgame_submit_answer');
    }
    return this.lastAnswer.completed ? $r('app.string.quizgame_view_result') : $r('app.string.quizgame_next_question');
  }

  private getActionButtonEnabled(): boolean {
    if (this.answering || this.resultLoading) {
      return false;
    }
    if (this.lastAnswer === null) {
      return this.selectedOptionId.length > 0;
    }
    return true;
  }

  // ── 结算 ──

  @Builder
  buildResult() {
    Scroll() {
      Column() {
        Column() {
          Text('🏆')
            .fontSize(56)
            .margin({ bottom: Spacing.SpaceSM })

          if (this.result !== null) {
            Text(this.result.result_type)
              .fontSize(Typography.FontDisplay)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)

            Text(Res.getf($r('app.string.quizgame_result_summary'), this.result.correct_count.toString(), this.result.total_questions.toString(), this.result.total_score.toString()))
              .fontSize(Typography.FontBody)
              .fontColor(Colors.TextSecondary)
              .margin({ top: Spacing.SpaceSM })

            Column({ space: 6 }) {
              ForEach(this.result.insights, (insight: string) => {
                Text(insight)
                  .fontSize(Typography.FontBody)
                  .fontColor(Colors.TextSecondary)
              }, (insight: string): string => insight)
            }
            .margin({ top: Spacing.SpaceML })
          } else {
            Text($r('app.string.quizgame_resulting'))
              .fontSize(Typography.FontBody)
              .fontColor(Colors.TextTertiary)
          }

          Button($r('app.string.quizgame_play_again'))
            .width('100%')
            .height(Spacing.ButtonHeight)
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.HarmonyBlue)
            .borderRadius(Spacing.RadiusCapsule)
            .margin({ top: Spacing.SpaceXL })
            .onClick(() => {
              this.startSession();
            })
        }
        .width('100%')
        .padding({ left: Spacing.SpaceML, right: Spacing.SpaceML, top: Spacing.SpaceXL, bottom: Spacing.SpaceXL })
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusXL)
        .shadow({ radius: 16, color: '#0F182431', offsetX: 0, offsetY: 4 })
        .alignItems(HorizontalAlign.Center)
        .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceXL, bottom: Spacing.SpaceXL })
      }
      .width('100%')
    }
    .layoutWeight(1)
    .width('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }
}
