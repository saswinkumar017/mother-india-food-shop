import { runCampaignMaintenance } from "./campaigns";
import { processChatPushOutbox } from "./chat_push";
import type { Env } from "./db";
import { app } from "./routes";

/**
 * Module Worker entry point.
 *
 * `Object.assign(app, ...)` keeps the default export callable through Hono's
 * `.fetch`/`.request` helpers while adding the scheduled handler Cloudflare
 * invokes every minute (see `triggers.crons` in wrangler.jsonc). The cron runs
 * campaign start/expiry transitions and drains the campaign event outbox even
 * when no admin app is open.
 */
interface ScheduledControllerLike {
  readonly scheduledTime?: number;
  readonly cron?: string;
}

interface ExecutionContextLike {
  waitUntil(promise: Promise<unknown>): void;
}

export default Object.assign(app, {
  async scheduled(
    controller: ScheduledControllerLike,
    env: Env,
    ctx: ExecutionContextLike,
  ): Promise<void> {
    const at = Number.isFinite(controller?.scheduledTime)
      ? Number(controller.scheduledTime)
      : Date.now();
    ctx.waitUntil(runCampaignMaintenance(env, at));
    ctx.waitUntil(processChatPushOutbox(env, at));
  },
});
