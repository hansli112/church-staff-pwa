// Entry point: declares the Cloud Functions and wires each to its handler.
// Handlers take their dependencies as arguments, built here and only here,
// so tests run them against the emulators without the Functions runtime.
import { existsSync } from 'node:fs';
import { isDeepStrictEqual } from 'node:util';

import { applicationDefault, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import { getStorage } from 'firebase-admin/storage';
import {
  onDocumentCreatedWithAuthContext,
  onDocumentDeleted,
  onDocumentDeletedWithAuthContext,
  onDocumentUpdatedWithAuthContext,
  onDocumentWritten,
  onDocumentUpdated,
  onDocumentWrittenWithAuthContext,
} from 'firebase-functions/v2/firestore';
import { onCall, onRequest, type CallableOptions, type CallableRequest, type Request } from 'firebase-functions/v2/https';
import type { Response } from 'express';
import { logger } from 'firebase-functions/v2';
import { defineSecret, type SecretParam } from 'firebase-functions/params';
import { onMessagePublished } from 'firebase-functions/v2/pubsub';
import { onSchedule, type ScheduleOptions } from 'firebase-functions/v2/scheduler';
import { onObjectFinalized } from 'firebase-functions/v2/storage';

import * as account from './account.js';
import * as activity from './activity.js';
import * as attendance from './attendance.js';
import * as offering from './offering.js';
import * as unavailable from './unavailable.js';
import * as swaps from './swaps.js';
import * as openCovers from './openCovers.js';
import * as calendar from './calendar.js';
import * as calendarKeep from './calendarKeep.js';
import * as calendarMove from './calendarMove.js';
import * as feed from './calendarFeed.js';
import * as eventSync from './eventSync.js';
import * as family from './family.js';
import * as church from './church.js';
import * as claim from './claim.js';
import * as claimAsks from './claimAsks.js';
import * as renames from './renames.js';
import * as pendingMembers from './pendingMembers.js';
import * as churchLink from './churchLink.js';
import { askedLanguages, churchPage as churchPageHandler } from './churchPage.js';
import { DEV_PROJECT, PROD_PROJECT, REGION, appUrl, runEach, type Caller, type Deps } from './common.js';
import * as funding from './funding.js';
import * as groupMembers from './groupMembers.js';
import * as notificationList from './notificationList.js';
import * as fundingApple from './fundingApple.js';
import * as fundingCloud from './fundingCloud.js';
import * as fundingEcpay from './fundingEcpay.js';
import * as fundingPlay from './fundingPlay.js';
import * as invites from './invites.js';
import * as joinRequests from './joinRequests.js';
import * as joinedPushes from './joinedPushes.js';
import * as nightHold from './nightHold.js';
import * as notifyOff from './notificationsOff.js';
import * as ledDuties from './ledDuties.js';
import { memoryGoogle } from './memoryGoogle.js';
import * as ministries from './ministries.js';
import * as move from './move.js';
import { logClientError as logClientErrorHandler } from './logging.js';
import * as notifications from './notifications.js';
import * as operator from './operator.js';
import * as photo from './photo.js';
import { writeDailyStats } from './stats.js';
import * as rosterChange from './rosterChange.js';
import * as rosterNewsQueue from './rosterNewsQueue.js';
import * as tempDutyLeads from './tempDutyLeads.js';
import * as rosterNotes from './rosterNotes.js';
import * as servicePastors from './servicePastors.js';
import * as serviceSettings from './serviceSettings.js';
import * as sharedSettings from './sharedSettings.js';
import * as smallGroups from './smallGroups.js';
import * as triggers from './triggers.js';
import * as webhook from './webhook.js';
import * as weeklyRoster from './weeklyRoster.js';
import { sendWeeklyReport } from './weeklyReport.js';
import { logRosterEdit } from './usage.js';

initializeApp();

// Dependencies
const deps = (): Deps => ({ db: getFirestore(), now: () => new Date(), fetch: globalThis.fetch });
const bucket = () => getStorage().bucket();
const withPush = <D extends Deps>(d: D) => ({ ...d, messaging: getMessaging(), appUrl: appUrl() });
const pushDeps = () => withPush(deps());

/**
 * onSchedule, except on the test project: Cloud Scheduler bills every job
 * there is. Only that project by name goes without, so production cannot
 * lose one. `dev-schedules.on` beside package.json deploys them there to
 * try one (docs/firebase-setup.md); a file, because the deploy reads this
 * code without the shell's or .env's variables, and the file goes up with
 * the source, where each instance reads it again.
 */
const schedulesDeployed =
  process.env.GCLOUD_PROJECT !== DEV_PROJECT ||
  process.env.FUNCTIONS_EMULATOR === 'true' ||
  existsSync(new URL('../dev-schedules.on', import.meta.url));
const scheduled = (opts: ScheduleOptions, handler: () => Promise<void>) =>
  schedulesDeployed ? onSchedule(opts, handler) : undefined;

/**
 * Dependencies that read secrets, with the secrets a function must list to
 * read them: a secret not listed fails only when read, in production. A
 * function takes both from one of these, through [callable] or [using].
 */
interface WithSecrets<D> {
  make: () => D;
  secrets: SecretParam[];
}
const withSecrets = <D>(secrets: SecretParam[], make: () => D): WithSecrets<D> => ({ make, secrets });

/**
 * A function other than a callable whose handler reads [w]'s dependencies:
 * [declare] gets [opts] with their secrets, and how to make them.
 */
const using = <D, const O extends object, F>(
  w: WithSecrets<D>,
  opts: O,
  declare: (opts: O & { secrets: SecretParam[] }, make: () => D) => F,
) => declare({ ...opts, secrets: w.secrets }, w.make);

// One key seals both the calendar refresh tokens and the webhook secrets
// (sealing.ts).
const oauthClientId = defineSecret('GOOGLE_OAUTH_CLIENT_ID');
const oauthClientSecret = defineSecret('GOOGLE_OAUTH_CLIENT_SECRET');
const sealKey = defineSecret('CALENDAR_TOKEN_KEY');
const hookDeps = withSecrets<webhook.WebhookDeps>([sealKey], () => ({ ...deps(), secretKey: sealKey.value() }));
// One adapter per warm instance; every access still reads the church's grant.
// The emulator on a demo project never reaches Google: there it is in memory.
const offline = process.env.FUNCTIONS_EMULATOR === 'true' && process.env.GCLOUD_PROJECT?.startsWith('demo-');
const google = offline ? memoryGoogle().google : calendar.googleApi();
const calDeps = withSecrets<calendar.CalDeps>([oauthClientId, oauthClientSecret, sealKey], () => ({
  ...withPush(hookDeps.make()),
  google,
  config: {
    clientId: oauthClientId.value(),
    clientSecret: oauthClientSecret.value(),
    redirectUri: `https://${REGION}-${process.env.GCLOUD_PROJECT}.cloudfunctions.net/calendarCallback`,
    appUrl: appUrl(),
    tokenKey: sealKey.value(),
  },
}));

function caller(req: CallableRequest): Caller | null {
  if (!req.auth) return null;
  const t = req.auth.token;
  return {
    uid: req.auth.uid,
    email: t.email,
    emailVerified: t.email_verified === true,
    name: typeof t.name === 'string' ? t.name : undefined,
    operator: t.operator === true,
  };
}

const callOpts = { region: REGION, cors: true, maxInstances: 10 };
/**
 * The app sends `{ warmup: true }` when a page that will call a function
 * opens, so a new instance has started (about 3 s) by the time it does.
 * Answered before anything is read or checked.
 */
const isWarmUp = (data: unknown) => typeof data === 'object' && data !== null && 'warmup' in data && data.warmup === true;
type Handler<D> = (d: D, c: Caller | null, data: unknown) => Promise<unknown>;
/** A callable function: [handler] with deps from [make], and the secrets they read; [opts] on top of callOpts. */
const callable = <D = Deps>(handler: Handler<D>, make: (() => D) | WithSecrets<D> = deps as () => D, opts: CallableOptions = {}) => {
  const w = typeof make === 'function' ? withSecrets([], make) : make;
  const secrets = w.secrets.length ? { secrets: w.secrets } : {};
  return onCall({ ...callOpts, ...secrets, ...opts }, (req) =>
    isWarmUp(req.data) ? { warm: true } : handler(w.make(), caller(req), req.data),
  );
};

// Churches
export const createChurch = callable(church.createChurch);
export const deleteChurch = callable(church.deleteChurch);
export const restoreChurch = callable(church.restoreChurch);
export const setChurchTimeZone = callable(church.setChurchTimeZone, calDeps);
export const renameChurch = callable(church.renameChurch);
export const setHeardFrom = callable(church.setHeardFrom);
export const churchPreview = callable(church.churchPreview);
export const purgeDeletedChurches = using(
  calDeps,
  { region: REGION, schedule: 'every day 03:00', timeZone: 'Asia/Taipei' },
  (opts, make) =>
    scheduled(opts, async () => {
      // Requests to join nobody answered in time go too (#88), and
      // notifications older than a month (#89). The name
      // stays: a renamed function is a new one, and deploy.sh runs
      // non-interactive, so it would stop at deleting this one.
      await runEach('daily purge', {
        churches: () => church.purgeDeletedChurches({ ...make(), bucket: bucket() }),
        joinRequests: () => joinRequests.forgetOldJoinRequests(deps()),
        notifications: () => notificationList.forgetOldNotifications(deps()),
        tempDutyLeads: () => tempDutyLeads.revokeOverDutyLeads(deps()),
        rosterNotes: () => rosterNotes.forgetOldRosterNotes({ ...deps(), bucket: bucket() }),
      });
    }),
);

// Church URL: /c/<id> pages, manifests and icons, through Hosting.
export const churchPage = onRequest({ region: REGION, maxInstances: 10 }, async (req, res) => {
  const r = await churchPageHandler(
    { ...deps(), bucket: bucket(), appUrl: appUrl() },
    req.path,
    askedLanguages((h) => req.get(h)),
  );
  res.status(r.status).set(r.headers).send(r.body);
});

// Church link: the daily content source
export const setLinkSource = callable(churchLink.setLinkSource);
export const fetchChurchLinks = scheduled(
  // Up to FETCH_CONCURRENCY churches are fetched at a time, each up to 30 seconds.
  { region: REGION, schedule: 'every 15 minutes', timeZone: 'Asia/Taipei', timeoutSeconds: 540 },
  async () => {
    await churchLink.fetchDueLinks(deps());
  },
);

// Who joined by invite since the admins were last told: often, so an
// hour after the last push is not much more.
export const sendJoinedPushes = scheduled(
  { region: REGION, schedule: 'every 15 minutes', timeZone: 'Asia/Taipei' },
  async () => {
    await joinedPushes.sendJoinedPushes(pushDeps());
  },
);

// What the quiet hours held (22:00 to 7:00), at 7:00.
export const sendHeldNotifications = scheduled(
  { region: REGION, schedule: 'every 15 minutes', timeZone: 'Asia/Taipei' },
  async () => {
    await nightHold.sendHeldNotifications(pushDeps());
  },
);

// 外部通知 (webhooks)
export const webhookSave = callable(webhook.webhookSave, hookDeps);
export const webhookRotateSecret = callable(webhook.webhookRotateSecret, hookDeps);
export const webhookSecret = callable(webhook.webhookSecret, hookDeps);
export const webhookTest = callable(webhook.webhookTest, hookDeps);
export const sendWeeklyNow = callable(weeklyRoster.sendWeeklyNow, calDeps);

// 自助搬家 (self-serve move from self-host)
const moveDeps = (): move.MoveDeps => ({ ...deps(), bucket: bucket() });
const moveOpts: CallableOptions = { timeoutSeconds: 300, memory: '1GiB' };
export const movePreview = callable(move.movePreview, moveDeps, moveOpts);
export const moveCommit = callable(move.moveCommit, moveDeps, moveOpts);
const claimDeps = () => ({ ...deps(), auth: getAuth() });
export const pendingClaims = callable(claim.pendingClaims, claimDeps);
export const claimPending = callable(claim.claimPending, () => withPush(claimDeps()));
export const mergePending = callable(claim.mergePending);
export const renamePending = callable(claim.renamePending);
export const renameMember = callable(renames.renameMember);
export const claimCandidates = callable(claimAsks.claimCandidates);
export const askClaim = callable(claimAsks.askClaim, pushDeps);
export const answerClaim = callable(claimAsks.answerClaim);
export const onPendingMemberDeleted = onDocumentDeleted(
  { region: REGION, document: 'churches/{cid}/pendingMembers/{pid}', retry: true },
  async (event) => {
    if (event.data) await pendingMembers.onPendingMemberDeleted(deps(), event.params.cid, event.data);
  },
);

// Service settings: compared edits and atomic configured duty renames.
export const editService = callable(serviceSettings.editService);
// Takes a 牧者 off a service, or gives it back to them.
export const setServicePastor = callable(servicePastors.setServicePastor);

// Groups (#82): a 事工's 負責人 arranging its duties, a group's 負責人
// adding or taking out its 同工, and who is on a duty's list (#94).
export const editLedDuties = callable(ledDuties.editLedDuties);
export const notifyPlanned = callable(rosterNewsQueue.notifyPlanned, pushDeps);
// Who of those it would tell has no notification of it on (#341).
export const notificationsOff = callable(notifyOff.notificationsOff);
export const askUnavailable = callable(unavailable.askUnavailable, pushDeps);
export const saveUnavailableDays = callable(unavailable.saveUnavailableDays);
export const remindUnavailable = callable(unavailable.remindUnavailable, pushDeps);
export const sendUnavailableDays = callable(unavailable.sendUnavailableDays);
// 家人: families, who see each other's serving and hear of those without an account.
export const addFamily = callable(family.addFamily, pushDeps);
export const answerFamily = callable(family.answerFamily);
export const removeFamily = callable(family.removeFamily);
export const removeFromHousehold = callable(family.removeFromHousehold);
export const familyCandidates = callable(family.familyCandidates);
export const onHouseholdWritten = onDocumentWritten(
  { region: REGION, document: 'churches/{cid}/households/{hid}', retry: true },
  async (event) => {
    await family.onHouseholdWritten(deps(), event.params.cid, event.data?.before, event.data?.after);
  },
);
// 備註 of a day's roster, and its files.
export const saveRosterNote = callable(rosterNotes.saveRosterNote, () => ({ ...deps(), bucket: bucket() }));
export const onRosterNoteWritten = onDocumentWritten(
  { region: REGION, document: 'churches/{cid}/rosterNotes/{rosterId}', retry: true },
  async (event) => {
    await rosterNotes.onRosterNoteWritten(
      { bucket: bucket() },
      event.params.cid,
      event.params.rosterId,
      event.data?.before.exists ? event.data.before.data()! : null,
      event.data?.after.exists ? event.data.after.data()! : null,
    );
  },
);
// 人數統計 (#93): 提醒 on 人數總覽, and 小組 that met together.
export const remindAttendance = callable(attendance.remindAttendance, pushDeps);
export const fillAttendanceTogether = callable(attendance.fillAttendanceTogether);
export const fillAttendanceByDuty = callable(attendance.fillAttendanceByDuty);
export const fillOffering = callable(offering.fillOffering);
export const readOffering = callable(offering.readOffering);
export const remindOffering = callable(offering.remindOffering, pushDeps);
export const askCover = callable(swaps.askCover, pushDeps);
export const coverCandidates = callable(swaps.coverCandidates);
export const swapCandidates = callable(swaps.swapCandidates);
export const askSwap = callable(swaps.askSwap, pushDeps);
export const answerSwap = callable(swaps.answerSwap, pushDeps);
export const undoSwap = callable(swaps.undoSwap, pushDeps);
export const withdrawSwap = callable(swaps.withdrawSwap);
// 首頁's 還沒有人接手 (#267), worked out again from what is there now: when
// a request, a member or a service's day changes.
export const onSwapRequestWritten = onDocumentWritten(
  { region: REGION, document: 'churches/{cid}/swapRequests/{id}', retry: true },
  async (event) => {
    await openCovers.syncOpenCover(deps(), event.params.cid, event.params.id);
  },
);
export const onCoversMemberWritten = onDocumentWritten(
  { region: REGION, document: 'churches/{cid}/members/{uid}', retry: true },
  async (event) => {
    await openCovers.onCoversMemberWritten(deps(), event.params.cid, event.data?.before, event.data?.after);
  },
);
export const onCoversRosterWritten = onDocumentWritten(
  { region: REGION, document: 'churches/{cid}/rosters/{rosterId}', retry: true },
  async (event) => {
    await openCovers.onCoversRosterWritten(deps(), event.params.cid, event.data?.before, event.data?.after);
  },
);
export const setGroupMember = callable(groupMembers.setGroupMember);
export const setMinistryColor = callable(ministries.setMinistryColor);
export const setDuty = callable(groupMembers.setDuty);
export const addByName = callable(groupMembers.addByName);
export const editSmallGroup = callable(smallGroups.editSmallGroup);

// Invites, and requests to join without one (#88)
export const previewInvite = callable(invites.previewInvite);
export const redeemInvite = callable(invites.redeemInvite, pushDeps);
export const requestToJoin = callable(joinRequests.requestToJoin, pushDeps);
export const withdrawJoinRequest = callable(joinRequests.withdrawJoinRequest);
export const answerJoinRequest = callable(joinRequests.answerJoinRequest, pushDeps);

// Account
export const deleteAccount = callable(account.deleteAccount, () => ({ ...deps(), auth: getAuth() }));
const providerTokens = account.providerTokens(process.env.GCLOUD_PROJECT ?? '');
export const adoptLink = callable(account.adoptLink, () => ({
  ...deps(),
  auth: getAuth(),
  checkToken: providerTokens,
  checkFirebaseToken: account.firebaseTokens(getAuth()),
}));

// Platform operator
export const adminSearchChurches = callable(operator.adminSearchChurches);
export const adminChurches = callable(operator.adminChurches);
export const adminRenameChurch = callable(operator.adminRenameChurch);
export const adminTransferAdmin = callable(operator.adminTransferAdmin);
export const adminRevokeAdmin = callable(operator.adminRevokeAdmin);
export const adminSetStatus = callable(operator.adminSetStatus);
export const adminStats = callable(operator.adminStats);
export const adminChurchMembers = callable(operator.adminChurchMembers);

export const dailyStats = scheduled(
  { region: REGION, schedule: 'every day 01:30', timeZone: 'Asia/Taipei' },
  async () => {
    await writeDailyStats(deps());
  },
);

// 週報: Monday morning, after dailyStats wrote Sunday's snapshot; prod
// only. GA4 and Search Console are read as search-console@ (GA4 viewer,
// Search Console restricted user) by impersonation: the runtime account
// has roles/iam.serviceAccountTokenCreator on it.
const resendKey = defineSecret('RESEND_API_KEY');
export const weeklyReport = scheduled(
  { region: REGION, schedule: 'every monday 09:00', timeZone: 'Asia/Taipei', secrets: [resendKey] },
  async () => {
    if (process.env.GCLOUD_PROJECT !== PROD_PROJECT) return;
    // scripts/firebase-project.sh makes a placeholder; Resend's keys start re_.
    if (!resendKey.value().startsWith('re_')) return logger.info('weeklyReport: no Resend key, not sent');
    await sendWeeklyReport({
      ...deps(),
      analytics: {
        accessToken: async () => (await applicationDefault().getAccessToken()).access_token,
        reader: `search-console@${PROD_PROJECT}.iam.gserviceaccount.com`,
        ga4Property: '557570984',
        gscSite: 'sc-domain:marthasit.com',
        project: PROD_PROJECT,
      },
      resend: { apiKey: resendKey.value(), from: '馬大別忙週報 <report@marthasit.com>', to: 'support@marthasit.com' },
    });
  },
);

// 雲端費用進度: payments arrive from the stores (and the website's ECPay
// payments, below) on their own; the operator only keeps the cost list.
export const adminFunding = callable(funding.adminFunding);
export const adminSetFundingCosts = callable(funding.adminSetFundingCosts);
export const adminRefundOnlineSupport = callable(fundingEcpay.adminRefundOnlineSupport);
/** [handler] for POST requests; anything else gets 405. */
const postOnly =
  (handler: (req: Request, res: Response) => Promise<void>) => async (req: Request, res: Response) => {
    if (req.method !== 'POST') {
      res.status(405).end();
      return;
    }
    await handler(req, res);
  };
// Built on first use: every function loads this file, only this one needs Apple's certificate.
let apple: fundingApple.AppleVerifier | undefined;
export const appStoreNotifications = onRequest({ region: REGION, maxInstances: 5 }, postOnly(async (req, res) => {
  if (!apple) {
    const { Environment } = await import('@apple/app-store-server-library');
    apple ??= fundingApple.appleVerifier(
      process.env.GCLOUD_PROJECT === PROD_PROJECT ? Environment.PRODUCTION : Environment.SANDBOX,
    );
  }
  res.status(await fundingApple.appStoreNotification(deps(), apple, req.body)).end();
}));
// Play Console sends to this topic. Throwing makes Pub/Sub deliver again.
export const playBillingNotifications = onMessagePublished(
  { topic: 'play-billing', region: REGION, retry: true, maxInstances: 5 },
  (event) => fundingPlay.playNotification(deps(), event.data.message.json, new Date(event.data.message.publishTime)),
);
// Cloud Billing budgets (prod's and dev's) publish this month's cloud
// spending to this topic (docs/firebase-setup.md). The topic lives in prod,
// where this is deployed for real; a notice that cannot be used is logged
// and dropped, and only a Firestore error makes Pub/Sub deliver again.
export const cloudBudgetNotifications = onMessagePublished(
  { topic: 'cloud-budget', region: REGION, retry: true, maxInstances: 2 },
  (event) => {
    const { message } = event.data;
    let body: unknown = null;
    try {
      body = message.json;
    } catch {
      // Not JSON: budgetNotification logs it.
    }
    return fundingCloud.budgetNotification(deps(), body, message.attributes, new Date(message.publishTime));
  },
);
// 線上支持 on the website, through ECPay (綠界). The support page posts to
// /support/pay (a Hosting rewrite to ecpayStart) and sends the browser on to
// ECPay; ECPay posts the result to ecpayNotify, and the payer comes back
// through ecpayReturn. Off until ECPAY_MERCHANT_ID and ECPAY_ENV are set
// (functions/.env.<project>) and the two secrets hold the store's real keys
// (docs/firebase-setup.md).
const ecpayHashKey = defineSecret('ECPAY_HASH_KEY');
const ecpayHashIv = defineSecret('ECPAY_HASH_IV');
const ecpayDeps = withSecrets([ecpayHashKey, ecpayHashIv], () =>
  fundingEcpay.ecpayConfig({
    merchantId: process.env.ECPAY_MERCHANT_ID,
    gateway: process.env.ECPAY_ENV,
    hashKey: ecpayHashKey.value(),
    hashIv: ecpayHashIv.value(),
    project: process.env.GCLOUD_PROJECT ?? '',
    appUrl: appUrl(),
  }),
);
export const ecpayStart = using(ecpayDeps, { region: REGION, maxInstances: 2 }, (opts, make) =>
  onRequest(
    opts,
    postOnly(async (req, res) => {
      const r = await fundingEcpay.ecpayStart(deps(), make(), req.body);
      res.set('Cache-Control', 'no-store').status(r.status).json(r.body);
    }),
  ),
);
// ECPay takes only "1|OK" as received; anything else is sent again later.
export const ecpayNotify = using(ecpayDeps, { region: REGION, maxInstances: 5 }, (opts, make) =>
  onRequest(
    opts,
    postOnly(async (req, res) => {
      const status = await fundingEcpay.ecpayNotify(deps(), make(), req.body);
      res.status(status).type('text/plain').send(status === 200 ? '1|OK' : '');
    }),
  ),
);
export const ecpayReturn = onRequest({ region: REGION, maxInstances: 5 }, (req, res) => {
  res.redirect(303, fundingEcpay.returnLocation(appUrl(), req.method === 'POST' ? req.body : null, req.path));
});
// Starts each month's target, refreshes the exchange rates, and drops
// 線上支持 orders nobody paid.
export const fundingDaily = scheduled(
  { region: REGION, schedule: 'every day 00:10', timeZone: 'Asia/Taipei' },
  async () => {
    const d = deps();
    await runEach('fundingDaily', {
      publish: () => funding.publishFunding(d),
      orders: () => fundingEcpay.dropExpiredOrders(d),
    });
  },
);

// Errors from web clients
export const logClientError = onCall({ ...callOpts, maxInstances: 3 }, (req) =>
  logClientErrorHandler(caller(req), req.data),
);

// Triggers. Those with `retry` are sent again for up to a day when they
// fail, an instance not starting in time too (2026-10-27); each must come
// to the same whether it runs once or again. Not those that push, unless it
// is the last thing they do: one sent before a later step failed would be
// sent twice.
// What the app reads of a church's settings on opening, copied to one doc.
// And a calendar picked there gets the church's own events: as long as it
// can take (a church may have hundreds), the rest is syncEventRosters'.
export const onSettingsWritten = using(
  calDeps,
  { region: REGION, document: 'churches/{cid}/settings/{doc}', retry: true, timeoutSeconds: 540 },
  (opts, make) =>
    onDocumentWritten(opts, async (event) => {
      const { cid, doc } = event.params;
      await runEach('settings written', {
        shared: async () => sharedSettings.isSharedSetting(doc) && sharedSettings.copySharedSettings(deps(), cid),
        move: async () => doc === 'calendar' && calendarMove.onCalendarPicked(make(), cid, event.data?.before, event.data?.after),
      });
    }),
);
export const onUserWritten = onDocumentWritten(
  { region: REGION, document: 'users/{uid}', retry: true },
  async (event) => {
    await runEach('user written', {
      name: () => triggers.syncProfileName(deps(), event.params.uid, event.data?.before, event.data?.after),
      opened: () => activity.onSeenChanged(deps(), event.params.uid, event.data?.before, event.data?.after),
    });
  },
);

export const onMemberDeleted = onDocumentDeletedWithAuthContext(
  { region: REGION, document: 'churches/{cid}/members/{uid}' },
  async (event) => {
    if (!event.data) return;
    await triggers.onMemberDeleted(pushDeps(), event.params.cid, event.data, triggers.editorOf(event));
  },
);

// The church's calendar must not go on with the Google account of someone
// who left: on its own, to be tried again without the pushes of
// onMemberDeleted, and as long as keeping its events first can take. It
// pushes too, but only once it is done, which no failure comes after.
export const onConnectorRemoved = using(
  calDeps,
  { region: REGION, document: 'churches/{cid}/members/{uid}', retry: true, timeoutSeconds: 540 },
  (opts, make) =>
    onDocumentDeleted(opts, async (event) => {
      await calendar.releaseCalendarIfConnector(withPush(make()), event.params.cid, event.params.uid);
    }),
);

export const onMemberDemoted = using(
  calDeps,
  { region: REGION, document: 'churches/{cid}/members/{uid}', retry: true },
  (opts, make) =>
    onDocumentUpdated(opts, async (event) => {
      if (!event.data) return;
      await triggers.onMemberUpdated(make(), event.params.cid, event.data.before, event.data.after);
    }),
);

export const onIdentitiesGiven = onDocumentUpdatedWithAuthContext(
  { region: REGION, document: 'churches/{cid}/members/{uid}' },
  async (event) => {
    if (!event.data) return;
    await triggers.onPastorMade(deps(), event.params.cid, event.data.before, event.data.after);
    await triggers.onIdentitiesGiven(pushDeps(), event.params.cid, event.data.before, event.data.after, triggers.editorOf(event));
    await activity.onGroupJoined(deps(), event.params.cid, triggers.personOf(event), event.data.before, event.data.after);
  },
);

export const onLogoUploaded = onObjectFinalized({ region: REGION, memory: '512MiB', retry: true }, async (event) => {
  await triggers.onLogoUploaded(
    { ...deps(), bucket: getStorage().bucket(event.data.bucket) },
    event.data.name,
    String(event.data.generation),
  );
});

// Roster changes (push and webhook) and duty reminders
export const onRosterWritten = onDocumentWrittenWithAuthContext(
  { region: REGION, document: 'churches/{cid}/rosters/{rosterId}' },
  async (event) => {
    // Written in the app (not by the backend): who arranged it.
    const editor = triggers.editorOf(event);
    if (editor && event.data?.after?.exists && !isDeepStrictEqual(event.data.before?.get('duties'), event.data.after.get('duties'))) {
      logRosterEdit(event.params.cid, event.params.rosterId, editor, 'app');
    }
    await activity.onRosterEdited(deps(), event.params.cid, triggers.personOf(event), event.data?.before, event.data?.after);
    await rosterChange.onRosterWritten(
      pushDeps(),
      event.params.cid,
      event.data?.before,
      event.data?.after,
      triggers.editorOf(event),
      event.id,
    );
  },
);

// 人數統計 written in the app, for the week's record of who reported.
export const onAttendanceDayWritten = onDocumentWrittenWithAuthContext(
  { region: REGION, document: 'churches/{cid}/attendance/{key}/days/{day}' },
  async (event) => {
    await activity.onAttendanceFilled(deps(), event.params.cid, triggers.personOf(event), event.data?.after);
  },
);

// An event's roster a 負責人 made, against its event's group in Google (#84).
// Its event is kept here too from then on (#228).
export const onEventRosterCreated = using(calDeps, { region: REGION, document: 'churches/{cid}/rosters/{rosterId}', retry: true }, (opts, make) =>
  onDocumentCreatedWithAuthContext(opts, async (event) => {
    if (!event.params.rosterId.startsWith('ev_') || !event.data) return;
    const deps = make();
    await calendar.checkEventRosterGroup(deps, event.params.cid, event.data, triggers.editorOf(event));
    await calendarKeep.onEventRosterMade(deps, event.params.cid, event.data);
  }),
);

export const sendRosterChanges = using(
  hookDeps,
  { region: REGION, schedule: 'every 5 minutes', timeZone: 'Asia/Taipei' },
  (opts, make) =>
    scheduled(opts, async () => {
      await webhook.sendQueued(make());
    }),
);

// 每天一則: each church's that is due this hour on its clock.
export const sendWebhookDigests = using(
  hookDeps,
  { region: REGION, schedule: '0 * * * *', timeZone: 'Asia/Taipei' },
  (opts, make) =>
    scheduled(opts, async () => {
      await webhook.sendDigests(make());
    }),
);

// 每週服事表: each church's that is due this hour on its clock. Calendar
// deps: it lists the week's events too.
export const sendWeeklyRosters = using(
  calDeps,
  { region: REGION, schedule: '0 * * * *', timeZone: 'Asia/Taipei', timeoutSeconds: 300 },
  (opts, make) =>
    scheduled(opts, async () => {
      await weeklyRoster.sendWeeklyRosters(make());
    }),
);

// Events' rosters against what was done in Google Calendar itself, at
// 6:30, 12:30 and 18:30 on each church's clock; the evening run comes
// before the reminders at 19:00, the hour most get them at. And, every
// hour, the churches' own events into the calendars they picked, and our
// copies of them (calendarMove.ts).
export const syncEventRosters = using(
  calDeps,
  { region: REGION, schedule: '30 * * * *', timeZone: 'Asia/Taipei', timeoutSeconds: 540 },
  (opts, make) =>
    scheduled(opts, async () => {
      await runEach('hourly calendar', {
        rosters: async () => console.log('event rosters synced', await eventSync.syncEventRosters(make())),
        moves: () => calendarMove.runDueMoves(make()),
      });
    }),
);

// Roster change pushes, once the editing has settled (15 minutes without a
// change, an hour at most) and not over quiet hours.
export const sendHeldRosterPushes = scheduled(
  { region: REGION, schedule: 'every 5 minutes', timeZone: 'Asia/Taipei' },
  async () => {
    await rosterNewsQueue.sendHeldPushes(pushDeps());
  },
);

// Every hour: duty reminders at the hour each picked, 安排服事's roster pushes
// left for after quiet hours, and 人數統計 at 21:00 (#85).
export const sendReminders = scheduled(
  { region: REGION, schedule: '0 * * * *', timeZone: 'Asia/Taipei' },
  async () => {
    const d = pushDeps();
    await runEach('hourly pushes', {
      reminders: () => notifications.sendReminders(d),
      planned: () => rosterNewsQueue.sendPlannedPushes(d),
      attendance: () => attendance.sendAttendanceReminders(d),
      offering: () => offering.sendOfferingReminders(d),
      swaps: () => swaps.sendSwapPushes(d),
    });
  },
);

// Photo recognition: Gemini on Vertex AI, signed as the Functions service
// account (roles/aiplatform.user), so no API key.
const vertex: photo.VertexConfig = {
  project: process.env.GCLOUD_PROJECT ?? '',
  accessToken: async () => (await applicationDefault().getAccessToken()).access_token,
};
export const recognizeRoster = callable(
  photo.recognizeRoster,
  () => ({ ...deps(), gemini: photo.geminiClient(vertex, photo.geminiModels(process.env.GEMINI_MODELS)) }),
  // One call an instance: opening a PDF is held to a memory budget measured
  // for the whole process (pdfCheck.ts).
  // So it takes more instances than the others' 10: past them a call gets a
  // 429, which apps from before #270c show as the month's photos used up.
  // The time counts from the first byte sent, as far as Google says: a 20 MB
  // file (28 MB sent) takes 224 s at 1 Mbps, and the models up to 160
  // (ALL_CALLS_MS). Stopped, it could not give the photo back.
  { timeoutSeconds: 420, memory: '1GiB', concurrency: 1, maxInstances: 50 },
);
export const photoQuota = callable(photo.photoQuota);
export const photoPrompt = callable(photo.photoPrompt);

// Calendar (Google OAuth, per church)
export const calendarAuthUrl = callable(calendar.calendarAuthUrl, calDeps);
export const calendarList = callable(calendar.calendarList, calDeps);
export const calendarSelect = callable(calendar.calendarSelect, calDeps);
export const calendarDisconnect = callable(calendar.calendarDisconnect, calDeps);
export const calendarEvents = callable(calendar.calendarEvents, calDeps);
export const calendarPast = callable(calendar.calendarPast, calDeps);
export const calendarWrite = callable(calendar.calendarWrite, calDeps);
// 服事加到手機日曆: the link a person's calendar app subscribes to, through
// Hosting (/ical/**).
const feedLinkDeps = withSecrets<feed.LinkDeps>(hookDeps.secrets, () => ({ ...hookDeps.make(), appUrl: appUrl() }));
export const calendarFeedUrl = callable(feed.calendarFeedUrl, feedLinkDeps);
export const calendarFeedReset = callable(feed.calendarFeedReset, feedLinkDeps);
export const calendarFeed = using(calDeps, { region: REGION, maxInstances: 10 }, (opts, make) =>
  onRequest(opts, async (req, res) => {
    const r = await feed.calendarFeed(make(), { method: req.method, path: req.path, ifNoneMatch: req.get('if-none-match') });
    res.status(r.status).set(r.headers).send(r.body);
  }),
);
export const calendarCallback = using(calDeps, { region: REGION }, (opts, make) =>
  onRequest(opts, async (req, res) => {
    res.redirect(303, await calendar.calendarCallback(make(), req.query as Record<string, unknown>));
  }),
);
