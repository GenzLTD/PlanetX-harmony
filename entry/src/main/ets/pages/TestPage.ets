/**
 * 测试页面
 * 用于验证 shared-core 和平台适配器的兼容性
 */

import { runCompatibilityTests } from '../test/CompatibilityTest';
import { PlatformAdapterFactory } from '../platform-adapter';

@Entry
@Component
struct TestPage {
  @State testResults: string = '点击按钮开始测试...';
  @State isRunning: boolean = false;
  
  build() {
    Column() {
      // 标题
      Text('兼容性测试')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .margin({ top: 40, bottom: 20 })
      
      // 测试按钮
      Button('运行测试')
        .width('80%')
        .height(50)
        .fontSize(18)
        .enabled(!this.isRunning)
        .onClick(async () => {
          await this.runTests();
        })
        .margin({ bottom: 20 })
      
      // 测试结果
      Scroll() {
        Text(this.testResults)
          .fontSize(14)
          .fontFamily('monospace')
          .padding(16)
          .width('100%')
      }
      .layoutWeight(1)
      .backgroundColor('#f5f5f5')
      .borderRadius(8)
      .width('90%')
      
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#ffffff')
  }
  
  /**
   * 运行测试
   */
  private async runTests(): Promise<void> {
    this.isRunning = true;
    this.testResults = '正在运行测试...\n';
    
    try {
      // 1. 运行兼容性测试
      this.testResults += '\n📦 Shared-Core 兼容性测试\n';
      this.testResults += '─'.repeat(40) + '\n';
      const compatResults = await runCompatibilityTests();
      this.testResults += compatResults + '\n';
      
      // 2. 测试平台适配器初始化
      this.testResults += '\n🔧 平台适配器测试\n';
      this.testResults += '─'.repeat(40) + '\n';
      
      try {
        const context = getContext(this);
        const adapters = await PlatformAdapterFactory.initialize(context);
        this.testResults += '✅ 平台适配器初始化成功\n';
        this.testResults += `   - Network: ${adapters.network ? 'Ready' : 'Failed'}\n`;
        this.testResults += `   - Storage: ${adapters.storage ? 'Ready' : 'Failed'}\n`;
        this.testResults += `   - Auth: ${adapters.auth ? 'Ready' : 'Failed'}\n`;
        this.testResults += `   - Device: ${adapters.device ? 'Ready' : 'Failed'}\n`;
      } catch (error) {
        this.testResults += `❌ 平台适配器初始化失败: ${(error as Error).message}\n`;
      }
      
      // 3. 测试设备信息
      this.testResults += '\n📱 设备信息\n';
      this.testResults += '─'.repeat(40) + '\n';
      
      try {
        const device = PlatformAdapterFactory.getDevice();
        const deviceInfo = await device.getDeviceInfo();
        this.testResults += `✅ 设备品牌: ${deviceInfo.brand}\n`;
        this.testResults += `   设备型号: ${deviceInfo.model}\n`;
        this.testResults += `   系统版本: ${deviceInfo.systemVersion}\n`;
        this.testResults += `   API 版本: ${deviceInfo.apiVersion}\n`;
      } catch (error) {
        this.testResults += `❌ 获取设备信息失败: ${(error as Error).message}\n`;
      }
      
      this.testResults += '\n✅ 所有测试完成！\n';
      
    } catch (error) {
      this.testResults += `\n❌ 测试失败: ${(error as Error).message}\n`;
    } finally {
      this.isRunning = false;
    }
  }
}
