/**
 * 通用工具函数
 */

/**
 * 生成唯一 ID
 */
export function generateId(): string {
  return `${Date.now()}-${Math.random().toString(36).substr(2, 9)}`;
}

/**
 * 深拷贝
 */
export function deepClone<T>(obj: T): T {
  return JSON.parse(JSON.stringify(obj)) as T;
}

/**
 * 防抖函数
 */
export function debounce<T extends Function>(
  func: T,
  wait: number
): (...args: Object[]) => void {
  let timeout: number | null = null;

  return (...args: Object[]): void => {
    if (timeout !== null) {
      clearTimeout(timeout);
    }
    timeout = setTimeout(() => {
      func(args[0], args[1], args[2], args[3], args[4]);
    }, wait);
  };
}

/**
 * 节流函数
 */
export function throttle<T extends Function>(
  func: T,
  limit: number
): (...args: Object[]) => void {
  let inThrottle = false;

  return (...args: Object[]): void => {
    if (!inThrottle) {
      func(args[0], args[1], args[2], args[3], args[4]);
      inThrottle = true;
      setTimeout(() => {
        inThrottle = false;
      }, limit);
    }
  };
}

/**
 * 重试函数
 */
export async function retry<T>(
  fn: () => Promise<T>,
  retries: number = 3,
  delay: number = 1000
): Promise<T> {
  let lastError: Error | null = null;

  for (let i = 0; i < retries; i++) {
    try {
      return await fn();
    } catch (error) {
      lastError = error instanceof Error ? error : new Error(String(error));
      if (i < retries - 1) {
        await new Promise<void>((resolve) => setTimeout(resolve, delay));
      }
    }
  }

  throw new Error(lastError ? lastError.message : 'Max retries reached');
}

/**
 * 安全 JSON 解析
 */
export function safeJsonParse<T>(json: string, fallback: T): T {
  try {
    return JSON.parse(json) as T;
  } catch (e) {
    return fallback;
  }
}
