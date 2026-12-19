"use server";

import { eq } from "drizzle-orm";
import { revalidatePath } from "next/cache";
import { cookies } from "next/headers";
import { redirect } from "next/navigation";

import {
  SESSION_COOKIE,
  SESSION_MAX_AGE,
  checkPasscode,
  createSessionToken,
} from "@/lib/auth";
import { getDb } from "@/lib/db";
import { segments } from "@/lib/db/schema";
import { processEmail } from "@/lib/ingest";
import { toSegmentValues } from "@/lib/segment-input";

export interface FormState {
  error?: string;
}

export async function login(
  _prev: FormState,
  formData: FormData,
): Promise<FormState> {
  const passcode = String(formData.get("passcode") ?? "");
  const next = String(formData.get("next") ?? "/");

  if (!passcode) return { error: "Enter the passcode." };

  let ok = false;
  try {
    ok = checkPasscode(passcode);
  } catch {
    return { error: "APP_PASSCODE is not configured on the server." };
  }
  if (!ok) return { error: "That passcode doesn't match." };

  const store = await cookies();
  store.set(SESSION_COOKIE, await createSessionToken(), {
    httpOnly: true,
    sameSite: "lax",
    secure: process.env.NODE_ENV === "production",
    path: "/",
    maxAge: SESSION_MAX_AGE,
  });

  // Only allow same-site redirects, so `?next=` can't bounce to another host.
  redirect(next.startsWith("/") && !next.startsWith("//") ? next : "/");
}

export async function logout() {
  const store = await cookies();
  store.delete(SESSION_COOKIE);
  redirect("/login");
}

function optional(formData: FormData, key: string): string | null {
  const value = String(formData.get(key) ?? "").trim();
  return value ? value : null;
}

export async function saveSegment(
  _prev: FormState,
  formData: FormData,
): Promise<FormState> {
  const id = optional(formData, "id");

  const result = toSegmentValues({
    kind: String(formData.get("kind") ?? ""),
    title: String(formData.get("title") ?? ""),
    vendor: optional(formData, "vendor"),
    confirmation: optional(formData, "confirmation"),
    startLocal: optional(formData, "startLocal"),
    startTz: String(formData.get("startTz") ?? "UTC"),
    endLocal: optional(formData, "endLocal"),
    endTz: optional(formData, "endTz"),
    fromLabel: optional(formData, "fromLabel"),
    toLabel: optional(formData, "toLabel"),
    fromCity: optional(formData, "fromCity"),
    toCity: optional(formData, "toCity"),
    address: optional(formData, "address"),
    travelers: formData.getAll("travelers").map(String),
    leg: optional(formData, "leg"),
    status: String(formData.get("status") ?? "confirmed"),
    costAmount: optional(formData, "costAmount"),
    costCurrency: optional(formData, "costCurrency"),
    notes: optional(formData, "notes"),
    link: optional(formData, "link"),
  });
  if (result.error !== undefined) return { error: result.error };
  const { values } = result;

  if (id) {
    await getDb().update(segments).set(values).where(eq(segments.id, id));
  } else {
    await getDb().insert(segments).values({ ...values, source: "manual" });
  }

  revalidatePath("/");
  revalidatePath("/inbox");
  redirect("/");
}

export async function deleteSegment(formData: FormData) {
  const id = String(formData.get("id") ?? "");
  if (!id) return;
  await getDb().delete(segments).where(eq(segments.id, id));
  revalidatePath("/");
  revalidatePath("/inbox");
  redirect("/");
}

/** Move an email-parsed segment out of the review queue and onto the timeline. */
export async function confirmSegment(formData: FormData) {
  const id = String(formData.get("id") ?? "");
  if (!id) return;
  await getDb()
    .update(segments)
    .set({ status: "confirmed", updatedAt: new Date() })
    .where(eq(segments.id, id));
  revalidatePath("/");
  revalidatePath("/inbox");
}

export async function discardSegment(formData: FormData) {
  const id = String(formData.get("id") ?? "");
  if (!id) return;
  await getDb().delete(segments).where(eq(segments.id, id));
  revalidatePath("/inbox");
}

/** Re-run the model over a stored email after a failed or poor parse. */
export async function reparseEmail(formData: FormData) {
  const id = String(formData.get("id") ?? "");
  if (!id) return;
  try {
    await processEmail(id);
  } catch (error) {
    console.error("Re-parse failed", id, error);
  }
  revalidatePath("/inbox");
}
