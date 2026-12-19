import { eq } from "drizzle-orm";

import { apiError, isUuid, syncResponse, withSession } from "@/lib/app-api";
import { getDb } from "@/lib/db";
import { inboundEmails } from "@/lib/db/schema";
import { processEmail } from "@/lib/ingest";

export const maxDuration = 60;

type Context = { params: Promise<{ id: string }> };

/** The original text of one forwarded email. */
export async function GET(request: Request, { params }: Context) {
  return withSession(request, async () => {
    const { id } = await params;
    if (!isUuid(id)) return apiError("Unknown email.", 404);
    const [email] = await getDb()
      .select({ body: inboundEmails.body })
      .from(inboundEmails)
      .where(eq(inboundEmails.id, id))
      .limit(1);
    return email ? Response.json(email) : apiError("Unknown email.", 404);
  });
}

/** Read the email again after a failed or poor parse. */
export async function POST(request: Request, { params }: Context) {
  return withSession(request, async () => {
    const { id } = await params;
    if (!isUuid(id)) return apiError("Unknown email.", 404);
    try {
      await processEmail(id);
    } catch (error) {
      // The failure is recorded on the email row, which the sync below returns.
      console.error("Re-parse failed", id, error);
    }
    return syncResponse();
  });
}
