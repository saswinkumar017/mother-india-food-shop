/** Consistent API errors across every /api/v1 route. */
export class ApiError extends Error {
  readonly status: number;
  readonly code: string;

  constructor(status: number, code: string, message?: string) {
    super(message ?? code);
    this.name = "ApiError";
    this.status = status;
    this.code = code;
  }
}

const domainErrors: Record<string, [number, string]> = {
  balance_already_zero: [409, "balance_already_zero"],
  invalid_partial_amount: [400, "invalid_partial_amount"],
  customer_not_found: [404, "customer_not_found"],
  customer_has_history_conflict: [409, "customer_has_history_conflict"],
  product_unavailable: [409, "product_unavailable"],
  product_not_found: [404, "product_not_found"],
  invalid_quantity: [400, "invalid_quantity"],
  empty_order: [400, "empty_order"],
  order_not_found: [404, "order_not_found"],
  invalid_transition: [409, "invalid_transition"],
  reason_required: [400, "reason_required"],
  adjustment_must_have_one_side: [400, "adjustment_must_have_one_side"],
  campaign_not_found: [404, "campaign_not_found"],
  campaign_published_conflict: [409, "campaign_published_conflict"],
  category_in_use_conflict: [409, "category_in_use_conflict"],
  snapshot_not_found: [404, "snapshot_not_found"],
};

export function fromKnownError(error: unknown): ApiError {
  if (error instanceof ApiError) return error;
  if (error instanceof Error && domainErrors[error.message]) {
    const [status, code] = domainErrors[error.message];
    return new ApiError(status, code, error.message);
  }
  if (error instanceof Error && /UNIQUE constraint failed/i.test(error.message)) {
    return new ApiError(409, "conflict", "Resource already exists");
  }
  return new ApiError(500, "internal_error", "Internal server error");
}
