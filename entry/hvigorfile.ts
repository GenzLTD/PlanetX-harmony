import { hapTasks } from '@ohos/hvigor-ohos-plugin';
import { hvigor, HvigorNode, HvigorPlugin } from '@ohos/hvigor';
import { OhosHapContext, OhosPluginId } from '@ohos/hvigor-ohos-plugin';
import * as fs from 'fs';
import * as path from 'path';

interface GatewayFields {
  USE_LOCAL_GATEWAY: boolean;
  LOCAL_GATEWAY_ORIGIN: string;
}

function parseEnv(text: string): Record<string, string> {
  const out: Record<string, string> = {};
  for (const rawLine of text.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (line.length === 0 || line.startsWith('#')) {
      continue;
    }
    const eq = line.indexOf('=');
    if (eq <= 0) {
      continue;
    }
    const key = line.slice(0, eq).trim();
    let value = line.slice(eq + 1).trim();
    if ((value.startsWith('"') && value.endsWith('"')) || (value.startsWith("'") && value.endsWith("'"))) {
      value = value.slice(1, -1);
    }
    out[key] = value;
  }
  return out;
}

function readGatewayFields(modulePath: string): GatewayFields {
  const filePath = path.resolve(modulePath, '../local-gateway.env');
  const fromFile = fs.existsSync(filePath) ? parseEnv(fs.readFileSync(filePath, 'utf8')) : {};
  const enabledRaw = process.env.USE_LOCAL_GATEWAY ?? fromFile.USE_LOCAL_GATEWAY ?? 'false';
  const origin = (process.env.LOCAL_GATEWAY_ORIGIN ?? fromFile.LOCAL_GATEWAY_ORIGIN ?? '').trim();
  const enabled = enabledRaw === 'true';
  if (enabled && !/^https?:\/\//.test(origin)) {
    throw new Error('USE_LOCAL_GATEWAY=true requires LOCAL_GATEWAY_ORIGIN to be an http(s) URL in local-gateway.env or the process environment');
  }
  if (origin.length > 0 && !/^https?:\/\//.test(origin)) {
    throw new Error('LOCAL_GATEWAY_ORIGIN must be an http(s) URL');
  }
  return { USE_LOCAL_GATEWAY: enabled, LOCAL_GATEWAY_ORIGIN: origin };
}

function writeFields(profile: ReturnType<OhosHapContext['getBuildProfileOpt']>, fields: GatewayFields): void {
  const option = profile.buildOption ?? {};
  const ark = option.arkOptions ?? {};
  ark.buildProfileFields = { ...(ark.buildProfileFields ?? {}), ...fields };
  option.arkOptions = ark;
  profile.buildOption = option;
  for (const item of profile.buildOptionSet ?? []) {
    const itemArk = item.arkOptions ?? {};
    itemArk.buildProfileFields = { ...(itemArk.buildProfileFields ?? {}), ...fields };
    item.arkOptions = itemArk;
  }
}

export function localGatewayEnvPlugin(): HvigorPlugin {
  return {
    pluginId: 'localGatewayEnv',
    apply(node: HvigorNode): void {
      hvigor.nodesEvaluated(() => {
        const ctx = node.getContext(OhosPluginId.OHOS_HAP_PLUGIN) as OhosHapContext;
        const fields = readGatewayFields(ctx.getModulePath());
        const profile = ctx.getBuildProfileOpt();
        writeFields(profile, fields);
        ctx.setBuildProfileOpt(profile);
        console.info(`[local-gateway] USE_LOCAL_GATEWAY=${fields.USE_LOCAL_GATEWAY} origin=${fields.LOCAL_GATEWAY_ORIGIN || '(cloud)'}`);
      });
    }
  };
}

export default {
  system: hapTasks, /* Built-in plugin of Hvigor. It cannot be modified. */
  plugins: [localGatewayEnvPlugin()]
};
