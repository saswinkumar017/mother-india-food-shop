# Mother India Food Shop — Agent Instructions

These instructions apply to every AI agent and developer working in this repository.

## 1. Project Context

Understand the project before making significant changes.

The authoritative project documents are:

- `docs/plan.md` — Product requirements, architecture, business rules, and technical decisions.
- `docs/feature-map.md` — Features and platform coverage.
- `docs/phases.md` — Implementation phases, priorities, and milestones.

These documents define the project's intended behaviour.

If implementation and documentation disagree, investigate and reconcile the discrepancy before proceeding. Never silently override established decisions.

## 2. Engineering Philosophy

Act as an experienced software engineer, not merely a code generator.

- Understand the existing implementation before changing it.
- Prefer simple, maintainable solutions.
- Use engineering judgment rather than following rigid implementation recipes.
- Reuse established patterns where appropriate.
- Introduce abstractions when they provide genuine value.
- Avoid unnecessary complexity, dependencies, and premature optimization.
- Consider security, reliability, scalability, and maintainability proportionate to the task.
- Do not modify unrelated functionality without a good reason.

You are encouraged to identify problems, suggest improvements, and challenge questionable architectural decisions. Explain significant trade-offs when they matter.

## 3. Architectural Boundaries

The system consists of:

- Next.js PWA: Public website, customer experience, and administration.
- Flutter: Android customer experience and full administration.
- Next.js API routes: The application backend.
- Firebase Authentication: Identity.
- Cloud Firestore: Data persistence.

Both clients share the same backend and API contract.

Preserve these boundaries:

- Next.js API is the only Firestore writer.
- Firebase Admin SDK remains server-side.
- Business rules and financial calculations are backend-authoritative.
- Flutter and Next.js clients must not independently implement authoritative business logic.
- One Flutter application serves all roles through role-based access.

Follow the established technology choices and documented architecture unless an explicit decision changes them.

## 4. Non-Negotiable Business and Data Rules

These rules protect the bakery's business operations and financial integrity.

- Money is stored as integer paise, never floating-point values.
- The ledger is append-only. Corrections require new entries.
- Financial balances are derived from the ledger; cached balances are rebuildable.
- Clients never determine authoritative prices, discounts, or settlement amounts.
- Order prices are calculated server-side.
- Orders are charged when completed, not when placed.
- Settlement applies the configured 10% discount to the full outstanding balance.
- Partial payments do not earn the settlement discount.
- Order and settlement creation must be idempotent.
- Offer eligibility and audience restrictions are enforced server-side.
- Regular-member content must not be accessible to guests.
- Related financial records and derived data must remain consistent.

Do not change these business rules without reconciling the authoritative documentation.

## 5. Security and Platform Constraints

- All mutations go through `/api/v1/*`.
- Protected requests require Firebase ID-token verification.
- Financial authorization uses the authoritative Firestore role.
- Validate external input using Zod.
- Administrative mutations must be auditable.
- Sensitive operations require the documented authentication safeguards.
- Never expose service-account credentials.
- Never cache administrative data in the service worker.
- Do not depend on unavailable Firebase Spark services.
- Respect the documented Firestore region, authentication format, hosting, and PWA decisions.

## 6. Product and UI/UX Expectations

The product is mobile-first.

Prioritize:

- Clear and efficient customer workflows.
- Practical mobile administration.
- Consistent experiences across web and Android.
- Accessible, responsive interfaces.
- Appropriate loading, empty, error, and offline states.
- Centralized design tokens.
- Data-driven products, offers, and festival campaigns.

Administrators must be able to manage customer-facing content without application releases.

Follow the existing design system and product requirements. Use design judgment to improve the experience without changing business behaviour.

## 7. Implementation and Validation

Use the repository's existing conventions and architecture.

For each task:

- Understand the relevant requirements and existing implementation.
- Make the necessary changes without unnecessary scope expansion.
- Add or update tests appropriate to the change.
- Update documentation when behaviour, architecture, or contracts change.
- Run relevant validation and report any checks that were not executed.

The project validation commands include:

```bash
pnpm lint
pnpm typecheck
pnpm test
pnpm build

flutter analyze
flutter test
```

Firestore rules tests must also be maintained.

The full validation suite is expected before merging, while individual development tasks should use appropriate targeted checks.

Never claim that tests passed without actually running them.

## 8. Working with Existing Code

- Do not assume existing code is correct.
- Do not rewrite working systems without justification.
- Do not introduce unnecessary architectural patterns.
- Do not make speculative changes to unrelated modules.
- Preserve backward compatibility where required.
- Consider all affected clients when changing API contracts.
- Prefer focused, reviewable changes.

When encountering an architectural limitation or requirement conflict, explain the issue and propose a reasonable solution rather than silently improvising.

## 9. Definition of Done

A feature is complete when it:

- Meets the documented requirements.
- Works on all applicable platforms.
- Preserves business and financial invariants.
- Enforces appropriate authorization.
- Has appropriate test coverage.
- Handles relevant loading, empty, error, and offline states.
- Updates relevant documentation.
- Passes required validation before merging.

A phase is complete when its documented exit criteria are satisfied.

## 10. Guiding Principle

Use engineering judgment.

These instructions define the boundaries within which you operate, not a rigid recipe for every task.

Explore the codebase, understand the problem, evaluate alternatives, and choose an appropriate solution.

**Be autonomous in implementation, disciplined in architecture, and uncompromising about financial integrity and security.**
