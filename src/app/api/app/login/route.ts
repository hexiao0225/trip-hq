import { z } from "zod";

import { apiError } from "@/lib/app-api";
import { checkPasscode, createSessionToken } from "@/lib/auth";
import { SECURITY_QUESTION } from "@/lib/config";

export const dynamic = "force-dynamic";

/** The sign-in question, so changing it on the web changes it in the app. */
export async function GET() {
  return Response.json({ question: SECURITY_QUESTION });
}

const Body = z.object({ answer: z.string().min(1).max(200) });

export async function POST(request: Request) {
  const body = Body.safeParse(await request.json().catch(() => null));
  if (!body.success) return apiError("Enter an answer.", 400);

  try {
    if (!checkPasscode(body.data.answer)) {
      return apiError("That answer doesn't match.", 401);
    }
    return Response.json({ token: await createSessionToken() });
  } catch (error) {
    console.error("App sign-in failed", error);
    return apiError("Sign-in isn't set up on the server.", 500);
  }
}
