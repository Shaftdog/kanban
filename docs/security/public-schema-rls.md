# Public-schema RLS remediation

Applied to kanban-staging on 2026-12-22. Source access model reviewed at commit 8dfc134634d9ee708e83e926ed17dd84b64aa4d7.

- Server-side Prisma accesses Postgres as the database owner. Owner access is preserved (RLS is not forced).
- Browser Supabase usage is authentication plus authenticated self-profile registration. Profiles allow SELECT/INSERT/UPDATE only for the JWT subject.
- The eight application tables have authenticated ownership policies; child rows follow projects -> milestones -> tasks. Cross-owner columns, dependencies, and tag associations are rejected on writes.
- Anonymous table access and browser TRUNCATE/REFERENCES/TRIGGER grants are removed.
- Migration metadata has RLS enabled with no policies and no anon/authenticated/service_role table grants. The resulting informational `rls_enabled_no_policy` notice is intentional deny-by-default.
- Postgres default table/sequence privileges no longer automatically grant browser roles access to future objects. New tables still require explicit RLS and reviewed grants.
- Private, boolean-only, fixed-search-path ownership helpers avoid self-referential dependency policy recursion; only authenticated may execute them.

## Applied Supabase migrations

1. `20261222192054 secure_kanban_public_rls`
2. `20261222192214 fix_kanban_dependency_policy_recursion`

The first verification detected recursive dependency-policy expansion; the second migration corrects it. Run both in order. These schema changes were applied through Supabase migrations, not Prisma's migration ledger. Reconcile the Prisma migration ledger before using `prisma migrate deploy` against this already-patched database; do not reapply or reset it.

## Verification

Run `tests/rls-isolation.sql` as the trusted database owner against the staging database. It uses synthetic two-user fixtures, 140 assertions covering owned insert/read/update/delete, cross-user visibility and write denial, registration, dependency helper success/denial, missing JWT, revoked admin grants, anonymous denial, and migration metadata denial. All fixture data is rolled back; tests do not read existing application records. Fixture absence was also verified separately.

Security Advisor: nine RLS-disabled errors before; zero afterward. Leaked-password protection remains disabled; the existing Pro subscription supports it. Settings review is documented privately. No subscription changes or spend occurred. Live deployed UI/login was not exercised; verification covers database paths and static app access-model review, not full UI end-to-end behavior.
