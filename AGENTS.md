# AGENTS.md - Simul8 (extension) Operating Rules

> Binding for all AI agent work opened in the `simul8/` repo. Inherits the
> platform rules from the aggregation root `../AGENTS.md` (the canonical
> file); this file carries the shared digest below plus the simul8-specific
> facts and invariants. Nothing here loosens a platform rule.

## Identity and kind

- Domain unit: **extension** (`simul8/vertical-registry.json` declares
  `kind: extension` - the third extension after serv8 and dev8). GitHub org:
  `Simul8-dev`. Website: `simul.sentin8.dev`.
- Group version: `VERSION` = `1.0.0`.
- Platform facade: `sentin8` git tag (current platform SDK line). Group
  facade: `simul8-sdk`.
- Registry: `vertical-registry.json` + `catalog.json` + `registry.md` (the
  readable registration contract).
- What it is: the external platform simulators. Every outside party the
  platform and its verticals depend on - mobile networks, SMS aggregators,
  card networks, payment schemes, identity verifiers and providers,
  certificate authorities, watchlists, collateral feeds - as enrolled
  services speaking each party's own wire protocol.

## Repository map

| Repo | Role |
|---|---|
| `simul8-sdk/` | Facade SDK workspace (`simul8::...` namespace): the simulator/scenario/run contracts, the control-plane vocabulary, and the shared simulator runtime used by every family service |
| `simul8-control/` | The control plane (`simul8:control`): scenario registry, simulated clock, seeded world, run log, per-env enable state |
| `simul8-mobile/` | GSM modem AT bridge, SMSC and mobile network, SMS aggregators (`simul8:mobile`) |
| `simul8-mail/` | HTTP SMTP relay and webhook receiver (`simul8:mail`) |
| `simul8-push/` | APNs and FCM endpoints (`simul8:push`) |
| `simul8-pki/` | Upstream ACME CA and DNS provider API (`simul8:pki`) |
| `simul8-identity/` | Enterprise OIDC/SAML identity provider (`simul8:identity`) |
| `simul8-cards/` | ISO 8583, ISO 20022 card, debit rail, wallet token service, scheme services (`simul8:cards`) |
| `simul8-payments/` | Outbound payment schemes and bank rails (`simul8:payments`) |
| `simul8-data/` | Identity verification, sanctions watchlist, collateral feed (`simul8:data`) |
| `simul8-clearing/` | Clearing house, crypto custodian, regulatory reporting portals (`simul8:clearing`) |
| `simul8-markets/` | Market venue feed, FIX/OUCH order entry (`simul8:markets`) |
| `simul8-openbanking/` | Open-finance FDX v6 provider surface (`simul8:openbanking`) |
| `simul8-console/` | Flutter operator console (built on `sentin8/sentin8-flutter`) |
| `simul8-site/` | Public website (`simul.sentin8.dev`) |
| `.github/` | Organisation profile repo (`Simul8-dev/.github`): the GitHub org landing page, the shared CI lane and dependabot |

## Build, run, and enroll

- Group make targets: `help`, `init` (create the `simul8` database, apply
  every service's SQL), `enroll`, `build` (`build-sdk` -> `build-services`),
  `test`, `sqlx-prepare`, `clean`, `status`, `start`, `stop`.
- Compile only via make targets; stamped builds (`SENTIN8_BUILD_PROFILE`,
  `SENTIN8_GIT_SHA`); group builds run `SQLX_OFFLINE=true`.
- Dependencies: platform SDK by git tag; `simul8-sdk` by git tag after the
  first release (a dev tree may carry the documented dev-tree patch until
  the tag ships). No path dep in a released manifest.
- Per-service PostgreSQL role (`simul8_{family}_service`, database `simul8`),
  `bypass_rls: false`, `cross_schema_grants` at zero by design.

## Registration contract

- `registry.md` is the declaration table: `service-registration.json`
  fragments for identity/metadata; the binary's `--print-registration`
  sections (admin scopes, event triggers, schedules, SQL, M2M grants,
  PostgreSQL roles, policy sets, relations, admin UI, service actions,
  OpenAPI) applied by `sentin8-cli vertical init` + `vertical enroll`.
- A simulator's ids are declared in its service registration (`SIMULATORS` in
  `src/registration.rs`) and seeded into `simul8:control` at enroll.

## Testing

- Per-service suites via `make test` (runtime SQL queries, no offline cache
  required).
- Contract tests for the deterministic scenario scripts against the protocol's
  own worked examples.
- The operator surface is exercised UI-only through the browser and the BFF
  proxy; e2e lives in `simul8-e2e`.

## Group invariants

1. A scenario is deterministic: the same inputs produce the same bytes; the
   script core reads no wall clock and no randomness.
2. A simulator answers only where it is enabled for the environment
   (`simul8.<simulator>.enabled`); a disabled simulator refuses with a typed
   503 and never pretends to succeed.
3. An environment adopts a simulator only by configuring it the same way it
   configures the real outside party (a provider row, a modem row, an upstream
   directory URL, an enterprise connection, an integration). Nothing defaults
   to a simulator; an unconfigured environment reaches the real party or fails
   as today.
4. Every simulated response is marked simulated, recorded in the run log, and
   written to the audit journal.
5. No simulator holds a production credential and no simulator is reachable
   from a live payment or customer flow.
6. A simulator never mints a real identity, token, or certificate.
7. A simulator never writes a consuming service's domain tables.
8. The control plane is never on a protocol request path: scenario and clock
   state reach the family services over MemBus and are cached there.
9. `env_id` scopes every simulator, scenario, seed row, and run.
10. No consuming service imports Simul8, calls its management API, or holds a
    compile-time dependency on it: simulators stand in at the outside party's
    address and protocol.

## Documentation map

- Group level: `README.md`, `DESIGN.md`, `BUSINESS.md`, `registry.md`,
  `VERSION`, `catalog.json`, `vertical-registry.json`; the programme design of
  record is the tree-root `design/sentin8-simul8-simulators-design.md`.
- Per repo: `README.md` + `DESIGN.md` + `BUSINESS.md` refreshed in the same
  change as code, per the `documents.md` spec at the aggregation root.
- Code comments reference the relevant `DESIGN.md` section.


<!-- AGENTS-DIGEST-START -->
## Platform Rules Digest

The binding rule set, restated compactly. This block is the embeddable
source of truth: every domain-unit group (`{group}/AGENTS.md` in each
vertical and extension repo) carries it verbatim - verified by
`scripts/check-agents-md.sh`. The sections below the digest expand these
rules; when the digest and a long section disagree, the long section wins
and the digest is repaired.

- **English only** in all communication and all written artifacts.
- **No em/en-dash** (U+2014/U+2013) in any repo artifact - use a spaced
  plain hyphen. Range and compound hyphens keep plain `-`.
- **No machine-absolute paths** (`/home/...`, `/Users/...`, drive letters)
  in any artifact - repo-relative or runtime-resolved references only;
  dependency pins by git tag, never local path deps or `[patch]` shims.
- **Scratch files only under `/tmp/`** (system temp, never tracked); never
  pipe raw output into the transcript - redirect to a `/tmp/` file, then
  read a small window.
- **Terminal discipline**: no `!` inside double quotes; check every
  command's result before continuing; chain defensively.
- **Design-first**: no implementation without a design-doc update + a
  `backlog.md` story + the service `README.md`/`DESIGN.md`/`BUSINESS.md`
  refresh, in the same change as the code. Comments reference `DESIGN.md`.
- **Documentation follows `documents.md`**: greenfield, reality over plans,
  no migrations/history/dates in docs, rustdoc standard for public items.
- **No service counts and no implementation-language names** in doc/site
  prose ("eleven services", "Rust service", "Built with Rust" badges are
  banned); literal make targets, file names, and code-fence hints are fine.
- **Target state only** - no phases, waves, transitional defaults, or
  partial ships.
- **SDK version discipline**: platform SDK is `1.0.x`; only the patch
  component changes without owner approval; pins propagate by git tag.
- **Event names**: `vertical:service:resource:operation`, colon-separated,
  no dots. Scope names follow the same shape.
- **Zero vertical references in the platform group**; verticals never touch
  the platform database; every cross-service edge rides one of the four
  planes (`acme`/`auth`/`sys`/`bus`), one-way, never on the request path.
- **Restarts/deploys only via the group Makefile wrappers** (Sentin8:Captain
  under the hood); no `pkill`/`kill`/direct CLI when a make target exists.
- **Compile only via make targets** (`make build` at group root, the
  service repo's `make build`); never run `cargo build/check/clippy`
  directly; a warning-emitting build is not acceptable.
- **No migration code** - greenfield; change the `CREATE TABLE` schema and
  structs, re-run init; `sqlx::query!` caches are committed per repo.
- **E2E is UI-only** through the browser + BFF proxy; no direct SQL, no
  direct backend calls, no auth bypass in tests.
- **Tenant isolation is mandatory**: RLS + `FORCE ROW LEVEL SECURITY` on
  every tenant table, `set_tenant_context` awaited on the same connection,
  explicit `env_id` filters, Shield (`sentin8-policy`) decides authorization
  from live-resolved roles, `scope` only pre-filters.
- **Persistence via Sentin8:DB / Sentin8:Storage only**; secrets as
  references; capped connection pools; each service its own schema, its own
  PostgreSQL role - cross-schema reads declared `cross_schema_grants`,
  never blanket.
- **Service data access order**: membus refresh → Bus event → owner HTTP
  API; never another service's tables; events self-contained in payload;
  triggers declared in `vertical-registry.json`, registered at enroll.
- **Domains derive from `SENTIN8_DOMAIN`** - nothing hardcoded; Sentin8:Proxy
  is the single ingress; post-quantum TLS exclusive via `sentin8-tls`.
- **Flutter**: one shared package (`sentin8/sentin8-flutter`); apps never
  call backends directly - always `Bff8ApiClient` through Sentin8:BFF.
- **Group repos**: services/apps are sibling child repos, facade SDKs are
  separate tag-pinned git repos; registration via `catalog.json` +
  `service-registration.json` + the binary's `--print-registration`, applied
  by `sentin8-cli vertical init` / `vertical enroll`.
<!-- AGENTS-DIGEST-END -->
