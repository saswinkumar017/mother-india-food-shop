import { NextResponse } from "next/server";
import { ZodError, type ZodType } from "zod";

export function ok<T>(data: T, status = 200) {
  return NextResponse.json(data, {
    status,
    headers: { "Cache-Control": "no-store" },
  });
}

export function fail(code: string, message: string, status = 400) {
  return NextResponse.json(
    { error: { code, message } },
    { status, headers: { "Cache-Control": "no-store" } },
  );
}

export async function parse<T>(request: Request, schema: ZodType<T>): Promise<T> {
  try {
    return schema.parse(await request.json());
  } catch (error) {
    if (error instanceof ZodError) {
      throw new Error(`validation_failed: ${error.issues.map((issue) => issue.message).join(", ")}`);
    }
    throw new Error("invalid_json");
  }
}

export function fromError(error: unknown) {
  const message = error instanceof Error ? error.message : "unexpected_error";
  const status = message.startsWith("validation_failed") || message.startsWith("invalid_") ? 400
    : message.includes("not_found") || message.includes("unavailable") ? 404
    : message.includes("forbidden") || message.includes("unauthor") ? 403
    : message.includes("conflict") || message.includes("already") || message.includes("transition") ? 409
    : 500;
  return fail(status === 500 ? "internal_error" : message.split(":")[0], message, status);
}
