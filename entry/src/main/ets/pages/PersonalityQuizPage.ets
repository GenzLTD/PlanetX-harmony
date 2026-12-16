/**
 * 星际人格测评页（ADR 0001 ②）
 *
 * 参数 source：hub | match | fleet（retake 仅兼容旧页）。答完 replaceUrl 到结果页并原样带回 source，栈上不留本页。
 * 进度挂在 EntryAbility 已 persist 的两个键上，杀进程后续答；不存 selectedIndex。
 * 不放 AppTabBar。
 */


import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import { GameApi } from '../shared-core/api/gameApi';
import { Colors, Spacing, Typography } from '../theme';
import { PlanetHero } from '../components/PlanetHero';
import { OptionItem } from '../components/OptionItem';
import { QuizProgressBar } from '../components/QuizProgressBar';
import { PrimaryCTA } from '../components/PrimaryCTA';
import { computePersonality } from '../personality/personalityBank';
import type { PersonalityResult } from '../personality/personalityBank';
import { getQuizQuestions } from '../personality/quizBank';
import type { QuizQuestion } from '../personality/quizBank';
import { Res } from '../common/Res';

@Entry
@Component
struct PersonalityQuizPage {
  @StorageLink('px_personality_step') step: number = 0;
  @StorageLink('px_personality_counts') countsJson: string = '{}';

  @State selectedIndex: number = -1;
  @State answered: boolean = false;
  @State submitLoading: boolean = false;
  @State source: string = 'hub';

  private traitCounts: Map<string, number> = new Map();
  private gameApi: GameApi | null = null;

  aboutToAppear(): void {
    try {
      const adapters = PlatformAdapterFactory.getAdapters();
      this.gameApi = new GameApi(adapters.network);
    } catch (_) {
      // 离线模式：仍可答完，同步会跳过
    }

    const params = this.getUIContext().getRouter().getParams() as Record<string, Object>;
    if (params) {
      const src: string = (params['source'] as string) || '';
      if (src === 'hub' || src === 'match' || src === 'fleet' || src === 'retake') {
        this.source = src;
      }
    }
    this.restoreProgress();
  }

  /**
   * step 必须是 0–7 的整数，counts 必须是特质计数字典。
   * 任一失败，两个键一起回到默认，避免半截坏数据续答。
   */
  private restoreProgress(): void {
    const counts: Map<string, number> | null = this.readCounts(this.countsJson);
    const stepOk: boolean = this.step >= 0 && this.step < getQuizQuestions().length && this.step === Math.floor(this.step);
    if (!stepOk || counts === null) {
      this.clearProgress();
      return;
    }
    this.traitCounts = counts;
    this.selectedIndex = -1;
    this.answered = false;
  }

  private readCounts(raw: string): Map<string, number> | null {
    let parsed: Object;
    try {
      parsed = JSON.parse(raw) as Object;
    } catch (_e) {
      return null;
    }
    if (parsed === null || Array.isArray(parsed)) {
      return null;
    }
    const rec: Record<string, Object> = parsed as Record<string, Object>;
    const map: Map<string, number> = new Map();
    const keys: string[] = Object.keys(rec);
    for (let i = 0; i < keys.length; i++) {
      const value: Object = rec[keys[i]];
      if (typeof value !== 'number') {
        return null;
      }
      const n: number = value as number;
      if (!Number.isFinite(n)) {
        return null;
      }
      map.set(keys[i], n);
    }
    return map;
  }

  private writeCounts(): void {
    const parts: string[] = [];
    this.traitCounts.forEach((count: number, key: string) => {
      parts.push('"' + key + '":' + count.toString());
    });
    this.countsJson = '{' + parts.join(',') + '}';
  }

  private clearProgress(): void {
    this.step = 0;
    this.countsJson = '{}';
    this.traitCounts = new Map();
    this.selectedIndex = -1;
    this.answered = false;
  }

  private currentQuestion(): QuizQuestion {
    const idx: number = (this.step >= 0 && this.step < getQuizQuestions().length) ? this.step : 0;
    return getQuizQuestions()[idx];
  }

  private selectOption(idx: number): void {
    if (this.answered) {
      return;
    }
    this.selectedIndex = idx;
  }

  private confirmAnswer(): void {
    if (this.answered || this.selectedIndex < 0 || this.selectedIndex > 3) {
      return;
    }
    this.answered = true;
    const trait: string = this.currentQuestion().options[this.selectedIndex].trait;
    const cur: number = this.traitCounts.get(trait) ?? 0;
    this.traitCounts.set(trait, cur + 1);
    this.writeCounts();

    const nextStep: number = this.step + 1;
    if (nextStep < getQuizQuestions().length) {
      this.step = nextStep;
      this.answered = false;
      this.selectedIndex = -1;
      return;
    }
    this.finishQuiz();
  }

  /**
   * 同步即使失败也换到结果页，避免把人卡在最后一题（与 ① 的落地即跳一致）。
   * replaceUrl 换掉本页，调用方留在下面。
   */
  private finishQuiz(): void {
    const personality: PersonalityResult = computePersonality(this.traitCounts);
    this.submitLoading = true;
    this.syncPersonality(personality, () => {
      this.clearProgress();
      this.getUIContext().getRouter().replaceUrl({
        url: 'pages/PersonalityResultPage',
        params: { 'type': personality.name, 'source': this.source }
      });
    });
  }

  private syncPersonality(p: PersonalityResult, onDone: () => void): void {
    if (this.gameApi === null) {
      onDone();
      return;
    }
    const payload: Record<string, Object> = {
      'personality_type': p.name,
      'personality_detail': p.tagline + ' | ' + p.desc,
    };
    this.gameApi.profileSync(payload).then((resp) => {
      if (resp.success) {
        return this.gameApi!.completeMission('personality');
      }
      return null;
    }).then((missionResp) => {
      if (missionResp !== null && missionResp.success && missionResp.data) {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.pquiz_toast_mission', missionResp.data.xp_earned), duration: 2000 });
      }
      onDone();
    }).catch(() => {
      onDone();
    });
  }

  build() {
    Stack() {
      Column() {
        PlanetHero({ imageUrl: $r('app.media.icon') })

        QuizProgressBar({
          current: this.step + 1,
          total: getQuizQuestions().length
        })

        Column() {
          Text(this.currentQuestion().q)
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(Colors.TextPrimary)
            .lineHeight(26)
            .width('100%')
            .padding(16)

          // 直连当前题的四个选项。ForEach 用下标做 key 时，换题不会重建子组件（25f0c95）。
          Column({ space: 10 }) {
            OptionItem({
              label: this.optionLabel(0),
              isSelected: this.selectedIndex === 0,
              onTap: () => {
                this.selectOption(0);
              }
            })
            OptionItem({
              label: this.optionLabel(1),
              isSelected: this.selectedIndex === 1,
              onTap: () => {
                this.selectOption(1);
              }
            })
            OptionItem({
              label: this.optionLabel(2),
              isSelected: this.selectedIndex === 2,
              onTap: () => {
                this.selectOption(2);
              }
            })
            OptionItem({
              label: this.optionLabel(3),
              isSelected: this.selectedIndex === 3,
              onTap: () => {
                this.selectOption(3);
              }
            })
          }
          .width('100%')
          .padding({ left: 12, right: 12, bottom: 16 })
        }
        .width('92%')
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusXL)
        .shadow({
          radius: 16,
          color: '#0F182431',
          offsetX: 0,
          offsetY: 4
        })
        .margin({ top: 12 })

        Blank()

        PrimaryCTA({
          label: this.step + 1 >= getQuizQuestions().length
            ? Res.get($r('app.string.pquiz_view_result'))
            : Res.get($r('app.string.pquiz_next')),
          canActivate: this.selectedIndex >= 0 && !this.answered,
          onConfirm: () => {
            this.confirmAnswer();
          }
        })
          .margin({ bottom: 16 })

        Row() {
          Text($r('app.string.pquiz_back'))
            .fontSize(13)
            .fontColor(Colors.TextTertiary)
            .onClick(() => {
              this.getUIContext().getRouter().back();
            })
        }
        .width('92%')
        .justifyContent(FlexAlign.Center)
        .padding({ bottom: 32 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Colors.BgPage)

      if (this.submitLoading) {
        Column() {
          LoadingProgress()
            .size({ width: 36, height: 36 })
            .color(Colors.HarmonyBlue)
          Text($r('app.string.pquiz_generating'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceSM })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#CCFFFFFF')
      }
    }
    .width('100%')
    .height('100%')
  }

  private optionLabel(idx: number): string {
    const letters: string[] = ['A', 'B', 'C', 'D'];
    const text: string = this.currentQuestion().options[idx].text;
    return (letters[idx] ?? '?') + ' ' + text;
  }
}
