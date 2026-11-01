#!/usr/bin/env node
/**
 * shared-core → shared-core-mirror 自动同步脚本
 *
 * 从 @looma/shared-core 的 TypeScript 源文件生成 ArkTS 兼容的 .ets 镜像文件。
 *
 * 用法：
 *   node scripts/sync-shared-core.mjs /path/to/shared-core/src
 *
 * 输出目录：entry/src/main/ets/shared-core-mirror/
 *
 * 转换规则：
 *   routes.ts        → apiRoutes.ets        静态路由常量 → 独立字符串常量
 *   types/*.ts       → types/*.ets          type 别名移除，function 移除，interface 保留
 *   createApi.ts     → api/*.ets            工厂函数 → class 封装
 */

import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

// ─── 配置 ──────────────────────────────────────────────────────

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const PROJECT_ROOT = path.resolve(__dirname, '..');
const OUT_DIR = path.join(PROJECT_ROOT, 'entry', 'src', 'main', 'ets', 'shared-core-mirror');

// header comment for generated files
const HEADER =
`/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: ${new Date().toISOString().slice(0, 19).replace('T', ' ')}
 * 生成脚本: scripts/sync-shared-core.mjs
 */`;

// ─── 主函数 ────────────────────────────────────────────────────

function main() {
  const srcArg = process.argv[2];
  if (!srcArg) {
    console.error('用法: node sync-shared-core.mjs <shared-core/src 路径>');
    process.exit(1);
  }
  const SRC = path.resolve(srcArg);

  // 验证源目录
  for (const f of ['constants/routes.ts', 'types/game.ts', 'types/resume.ts', 'api/createApi.ts']) {
    const fp = path.join(SRC, f);
    if (!fs.existsSync(fp)) {
      console.error(`❌ 找不到源文件: ${fp}`);
      process.exit(1);
    }
  }

  ensureDir(OUT_DIR);
  ensureDir(path.join(OUT_DIR, 'types'));
  ensureDir(path.join(OUT_DIR, 'api'));

  // 1. 路由
  const routes = parseRoutes(path.join(SRC, 'constants/routes.ts'));
  writeRoutes(routes);

  // 2. 类型
  for (const t of ['game', 'resume', 'auth', 'harmony']) {
    const ts = parseTypes(path.join(SRC, `types/${t}.ts`));
    writeTypes(t, ts);
  }

  // 3. API
  const apis = parseCreateApi(path.join(SRC, 'api/createApi.ts'));
  for (const [name, methods] of Object.entries(apis)) {
    writeApiClass(name, methods);
  }

  console.log('\n✅ 同步完成！输出目录:', OUT_DIR);
  console.log('  请检查生成的 .ets 文件并处理 TODO 标记');
}

// ─── 工具函数 ──────────────────────────────────────────────────

function ensureDir(dir) {
  if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
}

function readFile(fp) {
  return fs.readFileSync(fp, 'utf8');
}

// ─── 1. 路由解析 ──────────────────────────────────────────────

function parseRoutes(fp) {
  const src = readFile(fp);
  // 匹配 "KEY": "value" 行
  const re = /^\s*(\w+):\s*"([^"]+)"/gm;
  const routes = [];
  let m;
  while ((m = re.exec(src)) !== null) {
    routes.push({ key: m[1], path: m[2] });
  }
  return routes;
}

function writeRoutes(routes) {
  let out = HEADER + '\n\n';
  out += '/**\n * API 路由常量（ArkTS 兼容）\n * 文件名: apiRoutes.ets\n */\n\n';

  // 按前缀分组
  const groups = groupByPrefix(routes);

  for (const [group, items] of Object.entries(groups)) {
    out += `// ──── ${group} ────\n\n`;
    for (const r of items) {
      out += `export const ${r.key}: string = '${r.path}';\n`;
    }
    out += '\n';
  }
  fs.writeFileSync(path.join(OUT_DIR, 'apiRoutes.ets'), out, 'utf8');
  console.log(`  ✓ apiRoutes.ets (${routes.length} 条路由)`);
}

function groupByPrefix(routes) {
  const groups = {};
  for (const r of routes) {
    const prefix = r.path.split('/').slice(0, 3).join('/'); // e.g. /v1/auth, /v1/game
    if (!groups[prefix]) groups[prefix] = [];
    groups[prefix].push(r);
  }
  return groups;
}

// ─── 2. 类型解析 ──────────────────────────────────────────────

function parseTypes(fp) {
  const src = readFile(fp);

  // 提取 export interface 块（支持多行）
  const interfaces = [];
  const ifaceRe = /export\s+interface\s+(\w+)[^{]*\s*\{/;
  const lines = src.split('\n');
  let i = 0;
  while (i < lines.length) {
    const line = lines[i];
    const m = line.match(ifaceRe);
    if (m) {
      const name = m[1];
      let block = '';
      let depth = 0;
      while (i < lines.length) {
        const l = lines[i];
        block += l + '\n';
        // 计数花括号深度
        for (const ch of l) {
          if (ch === '{') depth++;
          if (ch === '}') depth--;
        }
        if (depth === 0) {
          // ArkTS 兼容：移除 export 关键字（struct 内不需要）
          block = block.replace(/^export\s+interface\s+/, 'export interface ');
          interfaces.push({ name, block: block.trim() });
          break;
        }
        i++;
      }
    }
    i++;
  }
  return { interfaces };
}

function writeTypes(name, types) {
  const basename = name + '.ets';
  let out = HEADER + '\n\n';
  out += '/**\n * 类型定义 — ArkTS 兼容\n * 源文件: types/' + basename.replace('.ets', '.ts') + '\n */\n\n';

  for (const iface of types.interfaces) {
    out += iface.block + '\n\n';
  }

  // ArkTS 兼容性后处理
  out = out
    // 替换 union 字面量类型（ArkTS 不支持 'a' | 'b' 作为单独类型）
    .replace(/:\s*["'][^"']+["']\s*\|\s*["'][^"']+["']/g, ': string') // 'a' | 'b' → string
    .replace(/:\s*["'][^"']+["']/g, ': string') // : 'single' → : string
    // 移除 | undefined（ArkTS 用 ? 即可）
    .replace(/\|\s*undefined/g, '')
    .replace(/\|\s*null/g, ' | null') // 保留 | null
    // 清理多余的 ? 标记
    .replace(/\?:\s*\|\s*/g, '?: ');

  fs.writeFileSync(path.join(OUT_DIR, 'types', basename), out, 'utf8');
  console.log(`  ✓ types/${basename} (${types.interfaces.length} 个接口)`);
}

// ─── 3. createApi 解析 ────────────────────────────────────────

/**
 * 解析 createApi.ts 中的工厂函数
 * 返回 { [apiName]: methods[] }
 */
function parseCreateApi(fp) {
  const src = readFile(fp);

  // 找到 createXxxApi 函数的定义
  const funcRe = /export\s+function\s+create(\w+)Api\s*\([^)]*\)\s*\{/g;
  const apis = {};

  let m;
  while ((m = funcRe.exec(src)) !== null) {
    const name = m[1]; // e.g. Game, Jobs, Resume
    // 从函数体中找到 return { ... }; 块
    const returnIdx = src.indexOf('return {', m.index);
    if (returnIdx === -1) continue;

    // 使用括号平衡找到 return 块的结束
    const returnContent = extractBalancedBlock(src, returnIdx + 7); // 跳过 'return '
    if (!returnContent) continue;

    const methods = parseMethodBlock(returnContent);
    if (methods.length > 0) {
      apis[name] = methods;
    }
  }

  return apis;
}

/** 从 src 中从 startIdx 开始提取一个括号平衡的块 */
function extractBalancedBlock(src, startIdx) {
  let depth = 0;
  let started = false;
  let end = startIdx;
  for (let i = startIdx; i < src.length; i++) {
    if (src[i] === '{') { depth++; started = true; }
    if (src[i] === '}') { depth--; }
    if (started && depth === 0) { end = i; break; }
  }
  if (!started) return null;
  // 内容不含最外层的花括号
  let inner = src.slice(startIdx + 1, end).trim();
  // 去掉结尾的分号
  inner = inner.replace(/;\s*$/, '');
  return inner;
}

function parseMethodBlock(block) {
  const methods = [];

  // 按 JSDoc 注释 + 方法名分割
  // 策略：找到所有 /** ... */ 后跟 methodName: 的位置
  const segments = block.split(/(\/\*\*[\s\S]*?\*\/\s*)/);

  for (let si = 1; si < segments.length; si += 2) {
    const commentBlock = segments[si];
    const after = segments[si + 1] || '';

    // 提取注释文本
    const commentMatch = commentBlock.match(/\/\*\*?\s*(.*?)\s*\*\//s);
    const comment = commentMatch ? commentMatch[1].trim() : '';

    // 在紧邻文本中找到方法名和定义
    const methodDef = after.trim();
    const methodRe = /^(\w+)\s*:\s*/;
    const m = methodDef.match(methodRe);
    if (!m) continue;

    const methodName = m[1];
    const methodBody = methodDef.slice(m[0].length);

    // 收集完整的方法调用（可能是多行且包含 client.xxx<>() 调用）
    const fullCall = collectFullCall(methodBody);

    const parsed = parseClientCall(fullCall);
    if (!parsed) {
      // 无法解析，回退为 GET → Object
      methods.push({
        name: methodName,
        comment,
        httpMethod: 'get',
        responseType: 'Object',
        routeRef: '',
        params: [],
        bodyParam: '',
      });
      continue;
    }

    methods.push({
      name: methodName,
      comment,
      ...parsed,
    });
  }

  return methods;
}

/** 收集完整的方法调用（可能跨行） */
function collectFullCall(text) {
  // 合并多个空格/换行为单个空格
  let call = text.replace(/\s+/g, ' ').trim();

  // 去掉尾部分号、逗号
  call = call.replace(/^\([^)]*\)\s*=>\s*/, ''); // 去掉箭头函数头部
  call = call.replace(/[,;]\s*$/, '');

  return call;
}

/** 解析 client.xxx<Type>(ROUTE, ...) 调用 */
function parseClientCall(call) {
  // 先判断 HTTP 方法类型
  const methodRe = /client\.(get|post|delete|put|patch|upload)<([^>]+)>\s*\(/;
  const mm = call.match(methodRe);
  if (!mm) return null;

  const httpMethod = mm[1];
  const responseType = mm[2];

  // 提取调用参数部分
  const argsStart = mm.index + mm[0].length;
  const argsStr = call.slice(argsStart);

  // 使用括号平衡提取参数列表
  const args = extractCallArgs(argsStr);

  // 提取路由引用
  let routeRef = '';
  if (args.length > 0) {
    routeRef = args[0].trim();
    // 对模板字面量提取 API_ROUTES 引用
    if (routeRef.includes('API_ROUTES.')) {
      // 只需 API_ROUTES 引用
      routeRef = routeRef;
    }
  }

  let params = [];
  let bodyParam = '';

  if (httpMethod === 'post' || httpMethod === 'put' || httpMethod === 'patch') {
    bodyParam = args.length > 1 ? args[1].trim() : 'payload';
  } else if (args.length > 1) {
    params = [args[1].trim()];
  }

  return { httpMethod, responseType, routeRef, params, bodyParam };
}

/** 提取函数调用参数（逗号分隔，括号平衡） */
function extractCallArgs(str) {
  const args = [];
  let depth = 0;
  let current = '';
  for (let i = 0; i < str.length; i++) {
    const ch = str[i];
    if (ch === '(' || ch === '{' || ch === '[') depth++;
    if (ch === ')' || ch === '}' || ch === ']') depth--;
    if (ch === ',' && depth === 0) {
      args.push(current.trim());
      current = '';
    } else if (depth < 0) {
      // 遇到结束括号，完成最后一个参数
      if (current.trim()) args.push(current.trim());
      break;
    } else {
      current += ch;
    }
  }
  if (current.trim()) args.push(current.trim());
  return args;
}

// ─── 4. API class 生成 ────────────────────────────────────────

function writeApiClass(name, methods) {
  const className = name + 'Api';
  const fileName = name.charAt(0).toLowerCase() + name.slice(1) + 'Api.ets';

  // 收集 imports
  const typeImports = new Set(['INetworkAdapter', 'ApiResponse']);
  const routeRefs = new Set();
  for (const m of methods) {
    if (isValidTypeName(m.responseType)) {
      typeImports.add(m.responseType);
    }
    // 提取路由引用
    // 处理 API_ROUTES.XXX 和模板字面量 `${API_ROUTES.XXX}/...`
    const routes = extractRouteConstants(m.routeRef);
    for (const r of routes) {
      routeRefs.add(r);
    }
  }

  // 拼装 class
  let out = HEADER + '\n\n';
  out += '/**\n * ' + className + ' — ArkTS 兼容\n * 源自 createApi.ts → create' + name + 'Api()\n */\n\n';

  out += "import type { INetworkAdapter } from '../../platform-adapter/interfaces';\n";
  out += "import type { ApiResponse } from '../../platform-adapter/platform-types';\n";
  out += "import * as R from '../apiRoutes';\n";

  // 类型导入（从 types/ 导入响应类型）
  const responseTypes = [...typeImports].filter(t => !['INetworkAdapter', 'ApiResponse', 'Object'].includes(t));
  if (responseTypes.length > 0) {
    // 类型 → 源文件映射
    const TYPE_FILE_MAP = {
      AuthResponse: 'auth', WechatAuthResponse: 'auth', GoogleAuthResponse: 'auth',
      UserProfile: 'auth', QuotaResponse: 'auth',
      HuaweiAuthResponse: 'harmony', HuaweiIapNotifyResponse: 'harmony',
      HuaweiIapVerifyResponse: 'harmony',
    };
    const grouped = {};
    for (const t of responseTypes) {
      const file = TYPE_FILE_MAP[t] || (name === 'Game' ? 'game' : 'resume');
      (grouped[file] ||= []).push(t);
    }
    for (const [file, types] of Object.entries(grouped)) {
      out += `import type { ${types.join(', ')} } from '../types/${file}';\n`;
    }
  }
  out += '\n';

  out += `export class ${className} {\n`;
  out += '  private client: INetworkAdapter;\n\n';
  out += '  constructor(client: INetworkAdapter) {\n';
  out += '    this.client = client;\n';
  out += '  }\n\n';

  for (const m of methods) {
    if (m.comment) {
      out += `  /** ${m.comment} */\n`;
    }

    const methodName = m.name;
    const returnType = `Promise<ApiResponse<${m.responseType}>>`;

    // 方法签名
    const paramList = buildParamList(m, routeRefs);
    out += `  ${methodName}(${paramList}): ${returnType} {\n`;

    // 方法体
    const body = buildMethodBody(m, routeRefs);
    out += body;
    out += '  }\n\n';
  }

  out += '}\n';

  fs.writeFileSync(path.join(OUT_DIR, 'api', fileName), out, 'utf8');
  console.log(`  ✓ api/${fileName} (${methods.length} 个方法)`);
}

/** 判断类型名是否为有效的导入名称（非内联类型） */
function isValidTypeName(name) {
  if (!name || name === 'Object' || name === 'void') return false;
  // 内联类型如 { message: string; id: string }
  if (name.includes('{') || name.includes(' ') || name.includes(':') || name.includes(';')) return false;
  return true;
}

/** 从 routeRef 字符串中提取 API_ROUTES 常量名列表 */
function extractRouteConstants(routeRef) {
  const names = [];
  const re = /API_ROUTES\.(\w+)/g;
  let m;
  while ((m = re.exec(routeRef)) !== null) {
    names.push(m[1]);
  }
  return names;
}

function buildParamList(method, routeRefs) {
  // 检测是否需要路径参数（基于 routeRef 是否含模板字面量）
  const hasPathParam = method.routeRef.includes('${');

  if (method.httpMethod === 'post' || method.httpMethod === 'put' || method.httpMethod === 'patch') {
    // POST/PUT 方法 — 检查是否有 body（排除无 body 的情况如 quizStart）
    const hasNoBody = method.name === 'quizStart' ||
                      method.name === 'leaveFleet' ||
                      (method.bodyParam === '' || method.bodyParam === 'undefined');
    if (hasNoBody) {
      return '';
    }
    return 'payload: Record<string, Object>';
  }

  if (hasPathParam) {
    // 模板字面量路径 — 提取变量名
    const varMatch = method.routeRef.match(/\$\{(\w+)\}/);
    const paramName = varMatch ? varMatch[1] : 'id';
    return `${paramName}: string`;
  }

  if (method.name === 'quizResult' || method.name === 'analysis' || method.name === 'delete') {
    // GET 需要 ID query param
    if (method.name === 'quizResult') return 'sessionId: string';
    if (method.name === 'analysis') return 'resumeId: string';
    return 'id: string';
  }

  if (method.name === 'search' || (method.params && method.params.length > 0 && method.params[0] !== '')) {
    return 'params: Record<string, Object>';
  }

  return '';
}

function buildMethodBody(method, routeRefs) {
  // 提取路由常量名
  const routes = extractRouteConstants(method.routeRef);
  const hasPathParam = method.routeRef.includes('${');

  // 构建路由表达式：API_ROUTES.XXX → R.XXX
  let routeExpr = method.routeRef.replace(/API_ROUTES\.(\w+)/g, 'R.$1');

  if (method.httpMethod === 'post') {
    const hasNoBody = method.name === 'quizStart' ||
                      method.name === 'leaveFleet' ||
                      (method.bodyParam === '' || method.bodyParam === 'undefined');
    if (hasNoBody) {
      return `    return this.client.post<${method.responseType}>(${routeExpr});\n`;
    }
    return `    return this.client.post<${method.responseType}>(${routeExpr}, payload);\n`;
  }

  if (method.httpMethod === 'put') {
    return `    return this.client.put<${method.responseType}>(${routeExpr}, payload);\n`;
  }

  if (method.httpMethod === 'patch') {
    return `    return this.client.patch<${method.responseType}>(${routeExpr}, payload);\n`;
  }

  if (method.httpMethod === 'delete') {
    if (hasPathParam) {
      const varMatch = method.routeRef.match(/\$\{(\w+)\}/);
      const paramName = varMatch ? varMatch[1] : 'id';
      const clean = routeExpr.replace(/\$\{\w+\}/g, '');
      return `    const url: string = ${clean} + ${paramName};\n` +
             `    return this.client.delete<${method.responseType}>(url);\n`;
    }
    return `    return this.client.delete<${method.responseType}>(${routeExpr});\n`;
  }

  // GET 方法
  if (method.httpMethod === 'upload') {
    return `    // TODO: upload 方法需要 ArkTS 文件上传适配\n` +
           `    return this.client.post<${method.responseType}>(R.${routes[0] || 'UNKNOWN'}, { 'file_path': filePath });\n`;
  }

  // 特殊 GET 方法 — quizResult / analysis 需要构造查询参数
  if (method.name === 'quizResult') {
    return `    const params: Record<string, Object> = { 'session_id': sessionId };\n` +
           `    return this.client.get<${method.responseType}>(${routeExpr}, params);\n`;
  }
  if (method.name === 'analysis') {
    return `    const params: Record<string, Object> = { 'resume_id': resumeId };\n` +
           `    return this.client.get<${method.responseType}>(${routeExpr}, params);\n`;
  }

  // 模板字面量 GET
  if (hasPathParam) {
    const varMatch = method.routeRef.match(/\$\{(\w+)\}/);
    const paramName = varMatch ? varMatch[1] : 'id';
    const clean = routeExpr.replace(/\$\{\w+\}/g, '');
    return `    const url: string = ${clean} + ${paramName};\n` +
           `    return this.client.get<${method.responseType}>(url);\n`;
  }

  // 带 params 的 GET
  if (method.name === 'search' || (method.params && method.params.length > 0 && method.params[0] !== '')) {
    return `    return this.client.get<${method.responseType}>(${routeExpr}, params);\n`;
  }

  // 简单 GET
  return `    return this.client.get<${method.responseType}>(${routeExpr});\n`;
}

// ─── 执行 ─────────────────────────────────────────────────────

main();
