import { syncResponse, withSession } from "@/lib/app-api";

export const dynamic = "force-dynamic";

export async function GET(request: Request) {
  return withSession(request, syncResponse);
}
