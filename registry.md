# simul8 - Extension Registry

Declarative registration contract for the simul8 extension. Applied by
`sentin8-cli vertical init` then `sentin8-cli vertical enroll`. No simulator
knowledge is compiled into the platform; everything here is runtime data.

## Where declarations live

| Declaration | File | Applied by |
|---|---|---|
| Service identity and metadata (type, binary, subdomain, health path, exposure, start priority, telemetry property, `extra_env`) | `{service}/service-registration.json` | `vertical enroll` |
| Captain catalogue entry (binary, database env var) | `catalog.json` (extension root) | Sentin8:Captain via `SENTIN8_CAPTAIN_CATALOG_PATHS` |
| Admin scopes, event triggers, schedules, SQL migrations, M2M grants, PostgreSQL roles + `cross_schema_grants`, policy sets, relations, admin UI, service actions, OpenAPI | The binary's `--print-registration --section=...` output (`Registration` in `{service}/src/registration.rs`) | `vertical enroll` |

The JSON fragment is identity and metadata only. Scopes, triggers, schedules,
SQL and grants are compile-time `const` slices emitted by the binary; the
`sql_dirs` JSON field is a legacy fallback that is inert once a binary resolves
(`{group}/AGENTS.md`).

## Services

| Service | Binary | Schema | Simulators it owns |
|---|---|---|---|
| `simul8:control` | `simul8-control` | `control` | Scenario registry, simulated clock, seeded world, run log, per-env enable state |
| `simul8:mobile` | `simul8-mobile` | `mobile` | GSM modem AT bridge, SMSC and mobile network, SMS aggregators |
| `simul8:mail` | `simul8-mail` | `mail` | HTTP SMTP relay, webhook receiver |
| `simul8:push` | `simul8-push` | `push` | APNs and FCM endpoints |
| `simul8:pki` | `simul8-pki` | `pki` | Upstream ACME CA, DNS provider API |
| `simul8:identity` | `simul8-identity` | `identity` | Enterprise OIDC/SAML identity provider |
| `simul8:cards` | `simul8-cards` | `cards` | ISO 8583, ISO 20022 card, debit rail, wallet token service, scheme services |
| `simul8:payments` | `simul8-payments` | `payments` | Outbound payment schemes and bank rails |
| `simul8:data` | `simul8-data` | `data` | Identity verification, sanctions watchlist, collateral feed |

## Admin scopes

Every service declares `simul8:{family}:{resource}:{action}` scopes in its
registration code - for example `simul8:cards:simulator:read`,
`simul8:cards:simulator:write`, `simul8:cards:sandbox:write`. No broad
`simul8:admin` or `simul8:read` scope exists.

**The external-party rule.** No platform or vertical service holds a Simul8
scope or calls a Simul8 API. A family service's protocol surface is the
outside party's wire protocol at the outside party's address; its management
surface is for the operator console and Sentin8:Dash only, through the BFF.

**Per-environment opt-in.** An environment adopts a simulator by adding the
provider configuration it would add for the real outside party. `simul8:control`
holds that record per `(env_id, family)` (`env_provider_configs`) and publishes
it over MemBus; a family service never reads another service's tables.

## Event families

All event names follow `vertical:service:resource:operation` with colon
separators, and ride the `simul8` stream family:

- `simul8:control:scenario:activated`
- `simul8:control:clock:advanced`
- `simul8:control:environment:reset`
- `simul8:mobile:message:submitted` / `:delivered` / `:received`
- `simul8:cards:authorisation:simulated` / `:declined`
- `simul8:payments:scheme:acknowledged`

## PostgreSQL roles

One role per service, `simul8_{family}_service`, declared with
`bypass_rls: false` and `database: "simul8"`. Cross-schema reads are declared
per table as SELECT-only `cross_schema_grants`; the extension keeps them at
zero, so every inter-service read goes through an API or a MemBus refresh.

## The safety interlock declaration

Each simulator service declares its simulator ids in its own registration
code (`SIMULATORS` in `src/registration.rs`), and `simul8:control` is seeded
with the same list at enroll. Per-environment enable state is a `control`
table row, not a registry field: enabling a simulator is an operator action
that is audited like any other mutation.
