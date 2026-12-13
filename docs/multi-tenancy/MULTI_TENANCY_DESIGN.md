# employeeOS multi-tenancy and per-tenant configuration: design

Status: **draft for review**. No app or database code has changed yet.

Goal: one employeeOS product that many client companies (tenants, called **orgs** here) use at once. Each org's data is isolated from every other org's. Each org gets only the modules and features its plan or contract includes.

---

## 1. Inventory

### 1.1 What the code shows (found by grepping `lib/`)

**Tables (23)**

| Module | Tables |
| --- | --- |
| Core | `user_info` |
| Hiring | `jobs`, `applications`, `interviews` |
| Kanban | `kanban_columns`, `kanban_tasks`, `kanban_task_assignees`, `kanban_task_subtasks`, `kanban_task_attachments` |
| Chat | `conversations`, `conversation_participants`, `messages`, `attachments`, `groups`, `message_reactions`, `chat_notifications` |
| Files | `folders`, `files`, `file_sharing`, `file_favorites`, `file_tags`, `user_file_folders`, `file_activity` |

**RPCs (20)**

| Module | RPCs |
| --- | --- |
| Kanban | `get_kanban_board`, `get_task_detail`, `create_column`, `delete_column`, `clear_column`, `reorder_columns`, `move_task_to_column`, `mark_task_complete`, `delete_task` |
| Chat | `get_user_conversations`, `get_conversation_by_id`, `get_conversation_page`, `get_messages_page`, `get_messages_by_ids`, `toggle_chat_reaction` |
| Files | `get_user_files`, `log_file_activity` |
| Hiring | `get_hiring_dashboard`, `recruitment_shortlist_application`, `recruitment_shortlist_applications` |

Only the two `recruitment_shortlist_*` functions and the chat pagination functions are in `supabase/migrations/`. The other RPCs, and every table definition, exist only in the live database.

**Storage buckets (4).** All four are read with `getPublicUrl`, so they are almost certainly public buckets.

| Bucket | Used in |
| --- | --- |
| `avatars` | `lib/core/user/user_info_service.dart` |
| `chat_attachment` | `lib/view/chat/data/datasources/chat_remote_datasource.dart` |
| `kanban-attachments` | `lib/view/kanban/data/datasources/kanban_remote_datasource.dart` |
| `file_attachments` | `lib/view/filemanager/data/datasources/filemanager_remote_datasource.dart` |

**Realtime (`postgres_changes`):** `messages`, `attachments`, `chat_notifications`, `message_reactions`. Only chat uses realtime.

**Env keys:** `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`. The app uses one Supabase project. The `VITE_` prefix suggests a Vite web app shares the same `.env` and database.

**Roles:** `user_info.role` holds `employee`, `hr` or `admin` (`lib/core/user/user_role.dart`). On the client, the hiring screens are hidden only in `appRedirectForPath` (`isEmployee`) and in `menu_drawer.dart` (`showRecruitment`).

### 1.2 What I need from you

Run these against the **production** project. Put the output in `supabase/` (schema) or send it over (query results). Never send key or password values.

| # | Artifact | How to export it |
| --- | --- | --- |
| 1 | Full schema: tables, columns, FKs, indexes, functions, triggers, RLS policies, views | `supabase login`, then `supabase link --project-ref <ref>`, then `supabase db dump --schema-only -f supabase/schema.sql` |
| 2 | Storage bucket settings | SQL: `select id, public, file_size_limit, allowed_mime_types from storage.buckets;` |
| 3 | Storage policies | SQL: `select policyname, cmd, roles, qual, with_check from pg_policies where schemaname = 'storage';` |
| 4 | Triggers on `auth.users` (how `user_info` rows and roles get created) | SQL: `select t.tgname, p.proname, pg_get_functiondef(p.oid) from pg_trigger t join pg_proc p on p.oid = t.tgfoid where t.tgrelid = 'auth.users'::regclass;` |
| 5 | Auth hooks and settings (custom access token hook, email confirmation, sign-up enabled) | Dashboard: Authentication, then Hooks, Sign In / Providers. A screenshot is fine. |
| 6 | Edge functions | `supabase functions list`, plus the source code if any exist |
| 7 | Cron jobs | SQL: `select jobname, schedule, command from cron.job;` (skip if `pg_cron` is not enabled) |
| 8 | Realtime publication | SQL: `select schemaname, tablename from pg_publication_tables where pubname = 'supabase_realtime';` |
| 9 | Row counts, to size the migration | SQL: `select relname, n_live_tup from pg_stat_user_tables order by 2 desc;` |
| 10 | Anything else that writes to this database: a careers site, the web app, scripts | A list with repo links |
| 11 | Environments | Do you have one Supabase project, or separate dev and prod projects? |

### 1.3 Security findings to check before multi-tenancy

These apply today, with one tenant.

1. **Role in user-editable metadata.** `UserCreationService` puts `role` into `user_metadata` at sign-up. Any signed-in user can change their own `user_metadata` with `auth.updateUser`. If a trigger or policy reads the role from `raw_user_meta_data`, any user can make themselves `admin`. Item 4 in 1.2 confirms whether this is the case. The fix is to keep roles only in a table that users cannot write to (`org_members`, section 3).
2. **Public buckets.** Anyone who has a file URL can read the file, with no login. Across tenants that becomes a data leak. Fix: section 4.5.
3. **Hiring access is enforced only on the client.** The redirect and menu checks hide screens, but they don't protect data. Unless RLS limits `applications` and `interviews` to HR and admin, any employee can query them directly.
4. **Admins create users from the client** (`signUpNewUserKeepCurrentSession`). In a multi-tenant product, creating users and inviting them to an org must happen on the server (an edge function using the service role), or a client could attach users to any org.

---

## 2. Tenancy model

| Model | How it works | Pros | Cons |
| --- | --- | --- | --- |
| **A. Shared DB + `org_id` + RLS** | Every row has `org_id`. Postgres RLS filters by the user's memberships. | One schema and one set of migrations. Cheap. Adding a tenant is one insert. Cross-tenant analytics for you. Works with Supabase realtime and storage policies. | One RLS mistake leaks data, so every table needs tests. A heavy tenant can slow the others. |
| B. Schema per tenant | One Postgres schema per org | Stronger isolation | Supabase's PostgREST and realtime expect a fixed set of schemas. Every migration runs N times. Painful past about 50 tenants. |
| C. Supabase project per tenant | A separate project, URL and key for each org | Full isolation. Data residency. Per-client backups. | About $25+ per month per tenant. Migrations and deploys repeated N times. The app needs a tenant-to-URL lookup before login. |

**Recommendation: A** for everyone. Offer **C** later, only as a paid enterprise option (data residency, compliance). The same app code supports both, because C is A with a single org in the database (section 6).

---

## 3. Data model

```sql
-- Create public.plans (section 3.2) first: organizations references it.
create table public.organizations (
  id          uuid primary key default gen_random_uuid(),
  slug        text unique not null,           -- used in invite links and the careers page URL
  name        text not null,
  plan_id     text not null references public.plans(id) default 'free',
  status      text not null default 'active' check (status in ('active','suspended','cancelled')),
  created_at  timestamptz not null default now()
);

create table public.org_members (
  org_id      uuid not null references public.organizations(id) on delete cascade,
  user_id     uuid not null references auth.users(id) on delete cascade,
  role        text not null check (role in ('owner','admin','hr','manager','employee','guest')),
  status      text not null default 'active' check (status in ('invited','active','disabled')),
  invited_by  uuid references auth.users(id),
  created_at  timestamptz not null default now(),
  primary key (org_id, user_id)
);
create index on public.org_members (user_id);

create table public.org_invites (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references public.organizations(id) on delete cascade,
  email       text not null,
  role        text not null,
  token_hash  text not null,
  expires_at  timestamptz not null,
  accepted_at timestamptz
);
```

`user_info` becomes a **global profile** (name, avatar, phone). One person can belong to several orgs. `user_info.role` is replaced by `org_members.role`. Keep the old column read-only during the transition.

### 3.1 How `org_id` reaches every table

Put `org_id uuid not null` on **every** tenant table, including child tables. Without it, child tables would need joins inside every policy. Two consequences:

- RLS policies stay one-line and can use an index (`org_id` is the first column of a btree index on every table).
- A child row cannot point at another org's parent. Composite FKs enforce this:

```sql
alter table public.kanban_tasks add unique (org_id, id);
alter table public.kanban_task_subtasks
  add constraint subtasks_task_same_org
  foreign key (org_id, task_id) references public.kanban_tasks (org_id, id) on delete cascade;
```

| Root tables (`org_id` set by the client or an RPC) | Child tables (`org_id` from the parent via composite FK) |
| --- | --- |
| `jobs`, `kanban_columns`, `conversations`, `folders`, `files` | `applications` (from `jobs`), `interviews` (from `applications`), `kanban_tasks` (from columns), `kanban_task_*`, `conversation_participants`, `messages`, `attachments`, `message_reactions`, `chat_notifications`, `groups`, `file_*`, `user_file_folders` |

For a child insert, a `BEFORE INSERT` trigger can copy `org_id` from the parent, so client code doesn't have to send it.

### 3.2 Plans, entitlements and settings

```sql
create table public.features (           -- catalog, seeded by migrations
  key         text primary key,          -- 'module.hiring', 'hiring.scorecards', 'limit.seats'
  module      text not null,             -- hiring | kanban | chat | files | dashboard | platform
  kind        text not null check (kind in ('flag','limit')),
  description text
);

create table public.plans (
  id    text primary key,                -- 'free' | 'pro' | 'enterprise'
  name  text not null
);

create table public.plan_entitlements (
  plan_id     text references public.plans(id),
  feature_key text references public.features(key),
  enabled     boolean not null default true,
  limit_value integer,                   -- null = unlimited (for kind = 'limit')
  primary key (plan_id, feature_key)
);

create table public.org_feature_overrides (   -- per-client deals, trials, add-ons
  org_id      uuid references public.organizations(id) on delete cascade,
  feature_key text references public.features(key),
  enabled     boolean,
  limit_value integer,
  reason      text,
  expires_at  timestamptz,
  primary key (org_id, feature_key)
);

create table public.org_settings (
  org_id      uuid primary key references public.organizations(id) on delete cascade,
  branding    jsonb not null default '{}',  -- logo_url, preset ('blue'...), font, app_name
  locale      text default 'en',
  timezone    text default 'UTC',
  disabled_features text[] not null default '{}'  -- the org admin switched these off themselves
);
```

**Effective entitlement** = plan entitlement, replaced by an override if one exists and hasn't expired, then forced off if the org listed it in `disabled_features`. The org admin can switch off things the plan includes. Only you (through an override or plan change) can switch on things it doesn't.

Starting feature catalog:

| Kind | Keys |
| --- | --- |
| Modules | `module.hiring`, `module.kanban`, `module.chat`, `module.files`, `module.dashboard` |
| Hiring | `hiring.custom_pipeline`, `hiring.scorecards`, `hiring.calendar_sync`, `hiring.careers_page`, `hiring.email_templates`, `hiring.ai_ranking`, `hiring.offers` |
| Kanban | `kanban.multiple_boards`, `kanban.sprints`, `kanban.custom_fields`, `kanban.automations`, `kanban.timeline_view` |
| Chat / files | `chat.groups`, `files.external_sharing` |
| Platform | `platform.sso`, `platform.audit_log`, `platform.api_access`, `platform.custom_branding` |
| Limits | `limit.seats`, `limit.storage_mb`, `limit.active_jobs`, `limit.boards`, `limit.ai_credits_month` |

**Configurable content per org** (later phases, but the tables are part of this design):

- `pipeline_templates`, `pipeline_stages(org_id, template_id, key, label, position, kind)`. These replace the hardcoded `InterviewRound` enum. Seed every org with today's stages: telephone, technical, selected, onboarding.
- `custom_field_defs(org_id, entity, key, label, type, options jsonb, required)`. Values go in a `custom_fields jsonb` column on `kanban_tasks`, `applications` and `jobs`.

---

## 4. Enforcement in the database

### 4.1 Helper functions

```sql
create schema if not exists app;

-- Orgs the caller belongs to. Read from the table each time, so removing a member takes effect immediately.
create or replace function app.org_ids() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select org_id from public.org_members
  where user_id = auth.uid() and status = 'active'
$$;

create or replace function app.has_role(p_org uuid, p_roles text[]) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.org_members
                 where org_id = p_org and user_id = auth.uid()
                   and status = 'active' and role = any(p_roles))
$$;

create or replace function app.has_feature(p_org uuid, p_key text) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce(
    (select o.enabled from public.org_feature_overrides o
      where o.org_id = p_org and o.feature_key = p_key
        and (o.expires_at is null or o.expires_at > now())),
    (select e.enabled from public.organizations g
       join public.plan_entitlements e on e.plan_id = g.plan_id
      where g.id = p_org and e.feature_key = p_key and g.status = 'active'),
    false)
  and not exists (select 1 from public.org_settings s
                  where s.org_id = p_org and p_key = any(s.disabled_features))
$$;

-- One call at the top of every RPC
create or replace function app.assert_access(p_org uuid, p_feature text, p_roles text[] default null)
returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if p_org is null or not exists (select 1 from app.org_ids() x where x = p_org) then
    raise exception 'ORG_ACCESS_DENIED' using errcode = '42501';
  end if;
  if p_feature is not null and not app.has_feature(p_org, p_feature) then
    raise exception 'FEATURE_NOT_ENABLED:%', p_feature using errcode = 'P0001';
  end if;
  if p_roles is not null and not app.has_role(p_org, p_roles) then
    raise exception 'ROLE_NOT_ALLOWED' using errcode = '42501';
  end if;
end $$;
```

Why look up the table rather than a JWT claim: a JWT claim stays stale until the token refreshes (up to an hour), so a removed member keeps access until then. Look up the table now. If profiling ever shows these helpers are slow, add an `org_ids` claim through a custom access token hook as a cache.

### 4.2 Policy templates

```sql
-- Members of the org, with the module enabled (kanban, chat, files)
alter table public.kanban_tasks enable row level security;
create policy org_rw on public.kanban_tasks for all to authenticated
  using      (org_id in (select app.org_ids()) and app.has_feature(org_id, 'module.kanban'))
  with check (org_id in (select app.org_ids()) and app.has_feature(org_id, 'module.kanban'));

-- Role-restricted module (hiring)
create policy hr_rw on public.applications for all to authenticated
  using      (app.has_role(org_id, array['owner','admin','hr']) and app.has_feature(org_id, 'module.hiring'))
  with check (app.has_role(org_id, array['owner','admin','hr']) and app.has_feature(org_id, 'module.hiring'));

-- Public careers form: anonymous users can apply to an active job of an org that has the careers page
create policy anon_apply on public.applications for insert to anon
  with check (exists (select 1 from public.jobs j
                      where j.id = job_id and j.org_id = applications.org_id and j.is_active
                        and app.has_feature(j.org_id, 'hiring.careers_page')));
```

Wrap the helpers in `(select ...)` as shown, so Postgres evaluates them once per query rather than once per row.

Chat and file sharing keep their existing per-user policies (participant, owner, shared-with). Add the org check to them with `AND`.

### 4.3 RPCs

Each of the 20 RPCs gets a `p_org_id uuid` parameter, and its first line becomes `perform app.assert_access(p_org_id, '<module key>', <roles or null>);`. While old app builds are still in use, `p_org_id` defaults to `null`, and a shim picks the caller's only org. Remove the shim once every user has the new build.

### 4.4 Limits

Check limits in the database, in `BEFORE INSERT` triggers or inside RPCs:

- `org_members`: count active members against `limit.seats`.
- `jobs` (where `is_active`): count against `limit.active_jobs`.
- Storage: total size of `storage.objects` under the org's prefix, checked against `limit.storage_mb` in the upload policy or an edge function.

### 4.5 Storage

- Make the 4 buckets **private**. Store objects under a path that starts with the org: `{org_id}/{module}/{...}`.
- Policy: `(storage.foldername(name))[1]::uuid in (select app.org_ids())`.
- On the client, replace `getPublicUrl` with `createSignedUrl` in the four datasources listed in 1.1. `cached_network_image` needs a stable cache key, so key images by storage path, not by the signed URL.
- Migration: copy existing objects to `{default_org_id}/...` and rewrite the stored URLs. This is a script (section 7, phase 6).

### 4.6 Realtime

`postgres_changes` applies the table's RLS to each subscriber, so the new policies cover chat. Also add `filter: 'org_id=eq.<org>'` to the channel subscriptions in `chat_remote_datasource.dart`, to reduce traffic.

---

## 5. Enforcement in the Flutter client

The database is the real security boundary. The client only hides what an org doesn't have and asks for the right org's data.

### 5.1 New `lib/core/tenant/` module (same layering as `core/auth`)

```
core/tenant/
  data/tenant_repository.dart      // rpc('get_tenant_config', {p_org_id})
  tenant_config.dart               // orgId, orgName, role, features Set<String>, limits Map<String,int>, branding
  bloc/tenant_cubit.dart           // TenantInitial | TenantLoading | TenantReady(config, memberships) | TenantError
  feature_gate.dart                // FeatureGate(feature:, child:, fallback:)
```

- Add the RPC `get_tenant_config(p_org_id)`. It returns one JSON object with the org, the caller's role, the effective features and limits, and `org_settings`. That is one round trip at login.
- Register `TenantRepository` in `initDependencies()` (`lib/core/di/dependency_injection.dart`) with `ServiceLocator.registerSingleton`, like the chat dependencies.
- `TenantCubit` listens to `AuthBloc`. On `Authenticated` it loads memberships, picks the last-used org (saved with `shared_preferences`) and loads its config. On sign-out it resets.
- **Org switcher** in the header for users in more than one org. On switch, reload the config and recreate the feature blocs.

### 5.2 Gating

| Where | Change |
| --- | --- |
| `core/routing/app_routes/app_redirects.dart` | `appRedirectForPath` takes a `TenantConfig?`. A map of path prefix to required feature and roles (`/app/hiring` and `/app/recruitment`: `module.hiring` plus owner, admin or hr; `/app/kanban`: `module.kanban`; and so on) replaces the `isEmployee` check. Redirect to `/splash` while the tenant is loading. |
| `auth_router_refresh_notifier.dart` | Also listen to the `TenantCubit` stream, so routes re-check when config or org changes. |
| `view/layout/presentation/widgets/menu_drawer.dart` | Replace `showRecruitment` with `tenant.can('module.hiring', roles: ...)`. Show each menu item only if its module is enabled. |
| Widgets | `FeatureGate(feature: 'hiring.scorecards', child: ..., fallback: UpgradeHint())` for sub-features. |
| Datasources | Read `orgId` from the current tenant. Add `.eq('org_id', orgId)` to queries and `org_id` to root-table inserts. Pass `p_org_id` to every RPC. |
| Errors | Map `FEATURE_NOT_ENABLED:*` and `ORG_ACCESS_DENIED` to a clear message in the existing error handlers. |

### 5.3 Branding

`ThemeBloc` already supports `Presets` and `Fonts`. When the tenant is ready, apply `branding.preset` and `branding.font` as the org default, and show `branding.logo_url` in the drawer and header. A user's own theme choice still wins unless the org sets `branding.locked = true`.

---

## 6. Flavors: runtime config vs build flavors

| | Runtime config per tenant (**recommended default**) | Flutter build flavors (white-label) |
| --- | --- | --- |
| What it is | One app in the stores. The org is decided at login from the membership, an invite link or the org slug. | A separate app build per client: its own name, icon, bundle ID and store listing |
| Cost per tenant | 0 (a database row) | A build pipeline, store accounts and a release cycle for each client |
| Fits | Every client | Enterprise clients who pay for their own branded app, or who need their own Supabase project (model C) |
| How | Section 5 | `flutter build --flavor acme --dart-define-from-file=flavors/acme.json`. The file holds `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `TENANT_SLUG` and the asset paths. The app code is unchanged, and the runtime config still controls features. |

So a flavor only decides **which backend and which org** the app starts with, plus its icon and name. Features always come from the database. One code path, no `if (flavor == ...)` in widgets.

`lib/main.dart` currently reads `VITE_SUPABASE_*` from `.env`. Switch to `String.fromEnvironment` with `--dart-define-from-file` so each flavor build carries its own values.

---

## 7. How clients request and toggle features

**Org admin console** (in the app, under Settings, for `owner` and `admin`):

- Members: invite, change role, disable, and see the seat count against the limit.
- Modules and features: toggles for everything the plan includes (writes `org_settings.disabled_features`). Features the plan doesn't include show as locked, with a **Request / Upgrade** button.
- Branding: logo, preset, font.
- Hiring: pipeline templates. Kanban: custom fields. (Phase 7.)

**Requests:** the Request button inserts into `feature_requests(org_id, feature_key, requested_by, note, status)`. You approve it in the platform console, which writes `org_feature_overrides` (for example a 14-day trial with `expires_at`) or changes the plan.

**Platform console** (only you, `platform_admins` table): list orgs, change plan, add or remove overrides, suspend an org, view usage. Start with a Flutter web route behind `platform_admins`, or simply the Supabase dashboard plus saved SQL, until there are about 10 clients.

**Billing (later):** Stripe Checkout. A webhook edge function sets `organizations.plan_id` and `status`.

Example plan mapping (your call, see the questions):

| Feature | Free | Pro | Enterprise |
| --- | --- | --- | --- |
| Modules | kanban, chat, files | all | all |
| `limit.seats` | 10 | 100 | unlimited |
| `limit.storage_mb` | 1,000 | 50,000 | custom |
| `limit.active_jobs` | 0 | 20 | unlimited |
| Scorecards, calendar sync, careers page | no | yes | yes |
| Sprints, automations, custom fields | no | yes | yes |
| AI ranking, SSO, audit log, custom branding | no | add-on | yes |

---

## 8. Migrating the current data

Run as separate migrations, in this order. Steps 1 to 5 don't change behavior for the current app build.

1. Create `organizations`, `org_members`, `plans`, `features`, `plan_entitlements`, `org_feature_overrides`, `org_settings` and the `app.*` helpers. Seed the catalog and plans.
2. Insert one org for the current company on the `enterprise` plan, so everything stays on.
3. Insert `org_members` from `user_info`: `admin` becomes `admin` (and pick one `owner`), `hr` becomes `hr`, everything else becomes `employee`.
4. Add a nullable `org_id` to every tenant table, backfill it with the default org, then `set not null`. Add the FKs, composite FKs and an `(org_id, ...)` index on each table.
5. Change the 20 RPCs to accept `p_org_id default null`, with the single-org shim.
6. Create a second **test org** with test users. Write SQL tests (pgTAP, `supabase test db`) checking that a user in org B can't read or write any org A row in any of the 23 tables, the 4 buckets or the 20 RPCs.
7. Replace the old policies with the section 4 policies on all tables. Ship this together with the client release (phase 3).
8. Later: drop `user_info.role` and remove the RPC shim.

Take a backup (`supabase db dump`, data included) before steps 4 and 7.

---

## 9. Rollout phases

Each phase can ship on its own.

| Phase | Ships | Visible to users |
| --- | --- | --- |
| 0 | Schema dump in the repo. Check and fix the 4 security findings in 1.3. | No |
| 1 | Org tables, default org, members, `org_id` backfill (section 8, steps 1 to 5) | No |
| 2 | Helpers, new RLS policies, RPC checks, isolation tests with a second org | No |
| 3 | `core/tenant` (`TenantCubit`, `get_tenant_config`), route and menu gating, `org_id` in datasources | Menus follow the plan |
| 4 | Plans and entitlements in use. Org admin settings page (members, feature toggles, branding). | Yes |
| 5 | Invites through an edge function (replaces client-side sign-up). Org switcher. Self-serve "create organization" sign-up. | Yes: new companies can join |
| 6 | Private buckets, `{org_id}/` paths, signed URLs, object migration script | No |
| 7 | Pipeline templates (replace `InterviewRound`), custom fields | Yes |
| 8 | Feature requests, platform console, Stripe billing, first white-label flavor | Yes |

---

## 10. Open questions

1. Can one person belong to several orgs (consultants, agencies, a parent company with subsidiaries)? This design assumes yes. If not, the org switcher can be dropped.
2. What writes to `applications` today: a careers website, a form, the web app? It needs `org_id` and the anonymous insert policy.
3. Is there a web app (the `VITE_` env names suggest one) on the same Supabase project? It must change in lockstep with phases 2 and 3.
4. Does any client need its data in a separate database or region (model C)?
5. Which plans and prices, and which features in each? The table in section 7 is only a starting point.
6. Has any client asked for their own branded app in the stores? If not, build flavors wait until phase 8 or later.
7. Can org admins switch features off themselves, or should only you control entitlements?
8. How big is production data (output of 1.2 item 9), and is a short maintenance window acceptable for section 8, step 4?
9. Do you have Supabase CLI access and separate dev and prod projects? Without a dev project, migrations get tested against production.
10. Who is the platform super-admin, and should that console be in the app or a separate web page?
