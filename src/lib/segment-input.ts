import { EVERYONE_IDS } from "@/lib/config";
import { KIND_IDS } from "@/lib/kinds";
import { localInputToDate } from "@/lib/time";

/** A booking as the web form and the iPhone app both submit it. */
export interface SegmentInput {
  kind: string;
  title: string;
  vendor: string | null;
  confirmation: string | null;
  /** Wall-clock time with no zone, "2026-12-20T14:35". */
  startLocal: string | null;
  startTz: string;
  endLocal: string | null;
  /** Null means "same as start". */
  endTz: string | null;
  fromLabel: string | null;
  toLabel: string | null;
  fromCity: string | null;
  toCity: string | null;
  address: string | null;
  travelers: string[];
  leg: string | null;
  status: string;
  costAmount: string | null;
  costCurrency: string | null;
  notes: string | null;
  link: string | null;
}

/** Check a submitted booking and turn it into column values. */
export function toSegmentValues(input: SegmentInput) {
  if (!KIND_IDS.includes(input.kind)) {
    return { error: "Pick a valid type." } as const;
  }

  const title = input.title.trim();
  if (!title) return { error: "Give it a title." } as const;

  const { startLocal, endLocal, startTz, endTz: endTzInput, ...rest } = input;
  const endTz = endTzInput || startTz;
  const startAt = localInputToDate(startLocal, startTz);
  const endAt = localInputToDate(endLocal, endTz);

  if (startAt && endAt && endAt.getTime() < startAt.getTime()) {
    return { error: "The end time is before the start time." } as const;
  }

  const travelers = input.travelers.filter((id) => EVERYONE_IDS.includes(id));
  if (travelers.length === 0) {
    return { error: "Pick at least one traveler." } as const;
  }

  return {
    values: {
      ...rest,
      title,
      travelers,
      startAt,
      startTz,
      endAt,
      endTz: endAt ? endTz : null,
      updatedAt: new Date(),
    },
  } as const;
}
