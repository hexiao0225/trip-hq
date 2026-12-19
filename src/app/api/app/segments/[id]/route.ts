import { and, eq } from "drizzle-orm";
import { IANAZone } from "luxon";
import { z } from "zod";

import { apiError, isUuid, syncResponse, withSession } from "@/lib/app-api";
import { getDb } from "@/lib/db";
import { segments } from "@/lib/db/schema";
import { SEGMENT_STATUSES } from "@/lib/kinds";
import { toSegmentValues } from "@/lib/segment-input";

type Context = { params: Promise<{ id: string }> };

/** Blank strings become null, as they do for the web form. */
const text = z
  .string()
  .max(10_000)
  .nullish()
  .transform((value) => value?.trim() || null);
const zone = z.string().refine((tz) => IANAZone.isValidZone(tz));
const localTime = z
  .string()
  .regex(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/)
  .nullish()
  .transform((value) => value ?? null);

const Body = z.object({
  /** True when adding. The app picks the id, so a retried save can't add twice. */
  isNew: z.boolean(),
  kind: z.string(),
  title: z.string().max(500),
  vendor: text,
  confirmation: text,
  startLocal: localTime,
  startTz: zone,
  endLocal: localTime,
  endTz: zone.nullish().transform((value) => value ?? null),
  fromLabel: text,
  toLabel: text,
  fromCity: text,
  toCity: text,
  address: text,
  travelers: z.array(z.string()),
  leg: text,
  status: z.enum(SEGMENT_STATUSES),
  costAmount: text,
  costCurrency: text,
  notes: text,
  link: text,
});

const GONE = "This booking was already deleted.";

export async function PUT(request: Request, { params }: Context) {
  return withSession(request, async () => {
    const { id } = await params;
    if (!isUuid(id)) return apiError("Unknown booking.", 404);

    const body = Body.safeParse(await request.json().catch(() => null));
    if (!body.success) return apiError("Some details weren't valid.", 400);

    const { isNew, ...input } = body.data;
    const result = toSegmentValues(input);
    if (result.error !== undefined) return apiError(result.error, 400);

    if (isNew) {
      await getDb()
        .insert(segments)
        .values({ ...result.values, id, source: "manual" })
        .onConflictDoUpdate({ target: segments.id, set: result.values });
    } else {
      const updated = await getDb()
        .update(segments)
        .set(result.values)
        .where(eq(segments.id, id))
        .returning({ id: segments.id });
      if (updated.length === 0) return apiError(GONE, 404);
    }
    return syncResponse();
  });
}

/** Accept a booking from the review queue onto the timeline. */
export async function POST(request: Request, { params }: Context) {
  return withSession(request, async () => {
    const { id } = await params;
    if (!isUuid(id)) return apiError("Unknown booking.", 404);
    // Only from pending: the other phone may have already dealt with it.
    await getDb()
      .update(segments)
      .set({ status: "confirmed", updatedAt: new Date() })
      .where(and(eq(segments.id, id), eq(segments.status, "pending")));
    return syncResponse();
  });
}

export async function DELETE(request: Request, { params }: Context) {
  return withSession(request, async () => {
    const { id } = await params;
    if (!isUuid(id)) return apiError("Unknown booking.", 404);
    await getDb().delete(segments).where(eq(segments.id, id));
    return syncResponse();
  });
}
