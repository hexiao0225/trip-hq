import "server-only";

import { createSessionToken, verifySessionToken } from "@/lib/auth";
import { LEGS, PETS, TIMEZONE_OPTIONS, TRAVELERS, TRIPS } from "@/lib/config";
import type { Segment } from "@/lib/db/schema";
import { KINDS } from "@/lib/kinds";
import {
  getPendingSegments,
  getRecentEmails,
  getTimelineSegments,
  resolveLeg,
  resolveTrip,
} from "@/lib/queries";
import { dateToLocalInput, dayKey } from "@/lib/time";

/**
 * The iPhone app's API.
 *
 * proxy.ts skips these routes because a redirect to an HTML login page is no
 * use to an app, so EVERY handler except login must go through `withSession`.
 * The bearer token is the same signed token the web keeps in its cookie.
 */

export function apiError(message: string, status: number): Response {
  return Response.json({ error: message }, { status });
}

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

export function isUuid(value: string): boolean {
  return UUID.test(value);
}

export async function withSession(
  request: Request,
  handler: () => Promise<Response>,
): Promise<Response> {
  const header = request.headers.get("authorization") ?? "";
  const token = header.startsWith("Bearer ") ? header.slice(7) : undefined;
  if (!(await verifySessionToken(token))) {
    return apiError("Please sign in again.", 401);
  }
  try {
    return await handler();
  } catch (error) {
    console.error("App API request failed", error);
    return apiError("The server had a problem. Try again in a moment.", 500);
  }
}

/** Trip, leg and day are worked out here so the app can't disagree with the web. */
function toAppSegment(row: Segment) {
  return {
    id: row.id,
    kind: row.kind,
    title: row.title,
    vendor: row.vendor,
    confirmation: row.confirmation,
    startAt: row.startAt,
    startTz: row.startTz,
    startLocal: dateToLocalInput(row.startAt, row.startTz) || null,
    endAt: row.endAt,
    endTz: row.endTz,
    endLocal: dateToLocalInput(row.endAt, row.endTz ?? row.startTz) || null,
    fromLabel: row.fromLabel,
    toLabel: row.toLabel,
    fromCity: row.fromCity,
    toCity: row.toCity,
    address: row.address,
    travelers: row.travelers,
    leg: row.leg,
    status: row.status,
    costAmount: row.costAmount,
    costCurrency: row.costCurrency,
    notes: row.notes,
    link: row.link,
    source: row.source,
    details: row.details,
    tripId: resolveTrip(row).id,
    legId: resolveLeg(row),
    day: row.startAt ? dayKey(row.startAt, row.startTz) : null,
  };
}

/**
 * Everything the app shows, in one response. Every change returns this too, so
 * saving costs a single round trip on a slow connection abroad.
 */
export async function syncResponse(): Promise<Response> {
  const [timeline, pending, emails] = await Promise.all([
    getTimelineSegments(),
    getPendingSegments(),
    getRecentEmails(),
  ]);

  return Response.json(
    {
      // A fresh token on each sync, so a phone in regular use stays signed in.
      token: await createSessionToken(),
      trips: TRIPS.map(({ id, name, summary, timezone, currency, milestones, legs }) => ({
        id,
        name,
        summary,
        timezone,
        currency,
        milestones,
        legIds: legs.map((leg) => leg.id),
      })),
      legs: LEGS.map(({ id, label, place }) => ({ id, label, place })),
      travelers: TRAVELERS.map(({ id, name, initial }) => ({ id, name, initial })),
      pets: PETS.map(({ id, name, initial }) => ({ id, name, initial })),
      kinds: KINDS.map(({ id, label, icon, ranged, fromLabel, toLabel }) => ({
        id,
        label,
        icon,
        ranged,
        fromLabel,
        toLabel,
      })),
      timezones: TIMEZONE_OPTIONS,
      segments: timeline.map(toAppSegment),
      pending: pending.map(toAppSegment),
      emails: emails.map((email) => ({
        id: email.id,
        subject: email.subject,
        fromAddress: email.fromAddress,
        receivedAt: email.receivedAt,
        parseStatus: email.parseStatus,
        parseError: email.parseError,
      })),
    },
    { headers: { "Cache-Control": "private, no-store" } },
  );
}
