/**
 * Shared-Core 兼容性测试
 * 验证 TypeScript 代码在 ArkTS 中的兼容性
 */

// 导入 shared-core 模块
import { User, QuizQuestion, ApiResponse } from '../shared-core/types';
import { formatDate, validateEmail, generateId } from '../shared-core/utils';
import { DEFAULT_CONFIG, API_ENDPOINTS } from '../shared-core/api/config';

/**
 * 测试结果
 */
interface TestResult {
  name: string;
  passed: boolean;
  message: string;
}

/**
 * 兼容性测试类
 */
export class CompatibilityTest {
  private results: TestResult[] = [];
  
  /**
   * 运行所有测试
   */
  async runAllTests(): Promise<TestResult[]> {
    this.results = [];
    
    // 类型定义测试
    await this.testTypeDefinitions();
    
    // 工具函数测试
    await this.testUtilityFunctions();
    
    // API 配置测试
    await this.testApiConfiguration();
    
    return this.results;
  }
  
  /**
   * 测试类型定义
   */
  private async testTypeDefinitions(): Promise<void> {
    try {
      // 测试 User 类型
      const user: User = {
        id: 'test-user-001',
        email: 'test@example.com',
        name: 'Test User',
        tier: 'free',
        provider: 'email',
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString()
      };
      
      this.addResult('User Type', true, `User created: ${user.email}`);
      
      // 测试 QuizQuestion 类型
      const question: QuizQuestion = {
        id: 'q-001',
        text: '测试问题',
        type: 'single',
        options: [
          { id: 'opt-1', text: '选项A', value: 1 },
          { id: 'opt-2', text: '选项B', value: 2 }
        ],
        required: true,
        order: 1
      };
      
      this.addResult('QuizQuestion Type', true, `Question created: ${question.text}`);
      
      // 测试 ApiResponse 类型
      const response: ApiResponse<User> = {
        success: true,
        data: user
      };
      
      this.addResult('ApiResponse Type', true, `Response success: ${response.success}`);
      
    } catch (error) {
      this.addResult('Type Definitions', false, (error as Error).message);
    }
  }
  
  /**
   * 测试工具函数
   */
  private async testUtilityFunctions(): Promise<void> {
    try {
      // 测试日期格式化
      const formattedDate = formatDate(new Date(), 'YYYY-MM-DD HH:mm:ss');
      this.addResult('formatDate', true, `Formatted: ${formattedDate}`);
      
      // 测试邮箱验证
      const validEmail = validateEmail('test@example.com');
      const invalidEmail = validateEmail('invalid-email');
      this.addResult(
        'validateEmail',
        validEmail && !invalidEmail,
        `Valid: ${validEmail}, Invalid: ${invalidEmail}`
      );
      
      // 测试 ID 生成
      const id1 = generateId();
      const id2 = generateId();
      this.addResult(
        'generateId',
        id1 !== id2 && id1.length > 0,
        `Generated IDs: ${id1.substring(0, 10)}..., ${id2.substring(0, 10)}...`
      );
      
    } catch (error) {
      this.addResult('Utility Functions', false, (error as Error).message);
    }
  }
  
  /**
   * 测试 API 配置
   */
  private async testApiConfiguration(): Promise<void> {
    try {
      // 测试默认配置
      this.addResult(
        'Default Config',
        DEFAULT_CONFIG.timeout > 0,
        `Base URL: ${DEFAULT_CONFIG.baseUrl}, Timeout: ${DEFAULT_CONFIG.timeout}ms`
      );
      
      // 测试 API 端点
      const loginEndpoint = API_ENDPOINTS.auth.login;
      this.addResult(
        'API Endpoints',
        loginEndpoint === '/auth/login',
        `Login endpoint: ${loginEndpoint}`
      );
      
    } catch (error) {
      this.addResult('API Configuration', false, (error as Error).message);
    }
  }
  
  /**
   * 添加测试结果
   */
  private addResult(name: string, passed: boolean, message: string): void {
    this.results.push({ name, passed, message });
  }
  
  /**
   * 获取测试摘要
   */
  getSummary(): string {
    const total = this.results.length;
    const passed = this.results.filter(r => r.passed).length;
    const failed = total - passed;
    
    return `测试完成: ${passed}/${total} 通过, ${failed} 失败`;
  }
}

/**
 * 运行兼容性测试
 */
export async function runCompatibilityTests(): Promise<string> {
  const test = new CompatibilityTest();
  const results = await test.runAllTests();
  
  let output = '=== Shared-Core 兼容性测试报告 ===\n\n';
  
  results.forEach(result => {
    const status = result.passed ? '✅' : '❌';
    output += `${status} ${result.name}: ${result.message}\n`;
  });
  
  output += `\n${test.getSummary()}\n`;
  
  console.info(output);
  return output;
}
