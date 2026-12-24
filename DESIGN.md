# Simul8 - Detailed Design Document

> Group-level design of the external platform simulators extension. The
> programme design of record and the complete simulator catalogue live at the
> tree root (`design/sentin8-simul8-simulators-design.md`); this file owns the
> extension-group specifics: what each repo ships, the registration contract,
> the shared control plane, and the group invariants.

## 1. Scope and Context

Simul8 is a domain unit of kind **extension** (`vertical-registry.json`),
structurally identical to a vertical (own database `simul8`, own facade SDK,
services enrolled via `vertical init` + `vertical enroll`), positioned as a
platform capability rather than a market vertical.

The extension owns the **outside world** the platform and its verticals
depend on. Each outside party is an enrolled service that speaks that party's
own wire protocol, driven by a deterministic scenario script, with an operator
surface.

**The external-party rule.** A simulator stands in at the outside party's
own address and protocol. No consuming service imports Simul8, calls its
management API, or depends on it at compile time; the service's existing
external-party adapter is unchanged. A sandbox environment resolves the
outside party's address to the simulator. Only the operator console and
Sentin8:Dash (through Sentin8:BFF) call a Simul8 management surface.

It consumes and never re-implements: identity (Sentin8:Auth), authorization
(Shield), durable events (Sentin8:Bus), audit (Sentin8:Sys), secrets
references (Sentin8:Secrets), the SDUI renderer and admin host
(Sentin8:Dash), the shared Flutter package (`sentin8/sentin8-flutter`).

```mermaid
graph TD
    subgraph SIM["simul8 - the outside world (independent; database simul8)"]
        SDK["simul8-sdk (facade + contracts + runtime)"]
        CTRL["simul8-control"]
        FAMILIES["simul8-{mobile,mail,push,pki,identity,cards,payments,data}"]
        CONSOLE["simul8-console (Flutter operator app)"]
    end
    PLAT["sentin8 platform group"]
    BANK["bank8 vertical group"]

    FAMILIES -- "rides" --> PLAT
    CTRL -- "rides" --> PLAT
    CONSOLE -- "BFF proxy (operator only)" --> PLAT
    SDK -- "git-tag pin" --> PLAT
    BANK -- "outside-party protocol + address (unchanged adapter)" --> FAMILIES
    PLAT -- "outside-party protocol + address (unchanged adapter)" --> FAMILIES
```

The two bottom edges are NOT API calls: the platform and bank groups hold no
Simul8 dependency and no service imports or calls a Simul8 management surface.
Each keeps its existing outside-party adapter; a sandbox environment resolves
the outside party's address to the simulator. The only callers of a Simul8
management surface are the console and Sentin8:Dash, through Sentin8:BFF.

## 2. Runtime Architecture

| Component | Kind | Notes |
|---|---|---|
| `simul8-control` | service (enrolled) | Scenario registry, simulated clock, seeded world, run log, per-env enable state. See `simul8-control/DESIGN.md` |
| `simul8-mobile` | service (enrolled) | GSM modem AT bridge, SMSC, SMS aggregators. See `simul8-mobile/DESIGN.md` |
| `simul8-mail` | service (enrolled) | HTTP SMTP relay, webhook receiver |
| `simul8-push` | service (enrolled) | APNs and FCM endpoints |
| `simul8-pki` | service (enrolled) | Upstream ACME CA, DNS provider API |
| `simul8-identity` | service (enrolled) | Enterprise OIDC/SAML identity provider |
| `simul8-cards` | service (enrolled) | ISO 8583, ISO 20022 card, debit rail, wallet token, scheme services |
| `simul8-payments` | service (enrolled) | Outbound payment schemes and bank rails |
| `simul8-data` | service (enrolled) | Identity verification, sanctions watchlist, collateral feed |
| `simul8-sdk` | facade repo (tag-pinned) | `simul8::{family}::contracts` wire types, the control-plane vocabulary, the shared simulator runtime (auth, tenant context, scenario cache, SDUI helpers) |
| `simul8-console` | Flutter app | The operator console, built on `sentin8/sentin8-flutter` |

Group Makefile targets: `help`, `init`, `enroll`, `build` (`build-sdk` ->
`build-services`), `test`, `sqlx-prepare`, `status`, `start`, `stop`, `clean`.

### 2.1 The shared simulator runtime

Every family service is built from the same skeleton, and that skeleton lives
in `simul8-sdk` so it can be tested once and never drifts: the service state,
the certificate-first authentication, the tenant context transaction, the
scenario cache fed by MemBus, the run recorder, the safety interlock, and the
SDUI page builders. A family service supplies its protocol handlers, its
scene scripts, and its registration data.

## 3. The Infrastructure Contract

The platform group owns the dev infrastructure (PostgreSQL 18 + Valkey). This
extension owns its own database `simul8`, one schema per service, one
PostgreSQL role per service (`simul8_{family}_service`, `bypass_rls: false`).
No service reads another service's tables; state is shared through MemBus
ephemeral updates or the public API.

## 4. Data Model (group level)

The control plane owns the cross-family records; each family owns its own
seeds and runs. Every tenant table carries `env_id` and forced RLS.

```mermaid
erDiagram
    SIMULATORS ||--o{ SCENARIO_ACTIVATIONS : "plays"
    SCENARIOS ||--o{ SCENARIO_ACTIVATIONS : "activated as"
    SIMULATORS ||--o{ RUNS : "records"
    SEEDS }o--|| SIMULATORS : "seeds"

    SIMULATORS {
        uuid id
        uuid env_id
        text family
        text simulator
        bool enabled
        text active_scenario
    }
    SCENARIOS {
        uuid id
        text family
        text simulator
        text name
        jsonb script
    }
    SCENARIO_ACTIVATIONS {
        uuid id
        uuid env_id
        uuid simulator_id
        text scenario
        timestamptz activated_at
    }
    RUNS {
        uuid id
        uuid env_id
        text simulator
        jsonb request
        jsonb response
        text outcome
        timestamptz created_at
    }
    SEEDS {
        uuid id
        uuid env_id
        text kind
        jsonb row
    }
```

## 5. Cross-Cutting Concerns

- **AuthN/AuthZ.** Every service authenticates a workload certificate first
  and a bearer token second; Shield decides every action; no handler compares
  scopes as its authority check.
- **Tenant + RLS.** `env_id` is the sole tenant key; every query runs inside a
  tenant transaction with `sentin8_set_tenant_context` awaited on the same
  connection; every query carries an explicit `env_id` predicate.
- **Audit.** Every mutation writes the audit journal in the same transaction
  as the domain row and pushes to Sentin8:Sys `POST /v1/audit`.
- **Events.** Outbox-first; the stream family is `simul8`; names are
  `simul8:{family}:{resource}:{operation}`.
- **Secrets.** Any credential a simulator needs is a reference, never a
  plaintext row.
- **Drain.** A service that owns a TCP listener stops accepting, drains
  in-flight connections, and exits cleanly on `upgrade-instance`.
- **TLS.** In-process via `sentin8-tls`; a simulator speaks plain TCP only on
  an internal listener it binds itself for protocols that are plain-text by
  definition (a serial modem's AT bridge).

### 5.1 Per-environment opt-in

**A simulator is configured, never assumed.** An environment adopts a simulator
by adding the same provider configuration it would add for the real outside
party - a `post.gateways` row, a push provider row, a modem row, an ACME
upstream directory, an auth enterprise connection, a payments integration.
Nothing defaults to a simulator, and an environment with no such configuration
reaches the real party or fails exactly as today.

`simul8:control` holds one `env_provider_configs` row per `(env_id, family)`:
the provider configuration the operator entered and the enable switch. The
record is published over MemBus, so a family service never reads another
service's tables and the control plane stays off the protocol request path.

The surface has four parts, all implemented:

- **Control plane record.** `GET/POST /v1/provider-configs` on `simul8:control`
  stores the per-environment provider configuration and the enable switch in
  `control.env_provider_configs`, and publishes
  `simul8:control:provider:configured` (`family`, `provider_kind`, `enabled`)
  to the `simul8` stream family.
- **Family declaration.** Each family service exposes `GET /v1/provider-config`
  (from `simul8::runtime`) declaring the provider-config rows an environment
  must configure - the provider kind, the config keys and the destination the
  operator points at the simulator (design §4.5(c)). The declaration comes
  from `SimulatorConfig::declaring`, so no console hardcodes a family's form.
- **Opt-in adoption.** `POST /v1/provider-config` on the family service adopts
  the simulator for the calling environment: the same provider configuration
  shape plus the enable switch, nothing defaulted. The family owns the grant,
  so one call writes an `enabled` row in `{schema}.simulators` for every
  simulator id the family owns and returns them (`simulators`).
- **Gate authority.** The family's own `{schema}.simulators` enabled row is
  what the interlock reads. The control plane's `env_provider_configs` row is
  the operator-facing record and its `enabled` switch is carried onto the
  family's gate rows: `refresh_opt_in` seeds them at boot, and the direct Bus
  consumer on the env-scoped `simul8` stream overwrites them when
  `simul8:control:provider:configured` names this family - so an operator's
  disable takes effect without a restart, and a boot-time seed never clobbers
  a per-simulator enable/disable made on the family (`POST
  /v1/simulators/{simulator}/enable|disable`). The read-side opt-in cache
  (`opt_in`/`active_opt_in`) is loaded at boot and refreshed by the same
  consumer; it never sits on the request path.
- **Safety interlock.** Every protocol handler calls
  `simul8::runtime::gate_protocol`: a simulator answers only where the
  environment opted in AND enabled the simulator; otherwise it refuses 503
  `simulator_disabled` rather than pretending to succeed (design §4.5(d)).

See `../design/sentin8-simul8-simulators-design.md` §4.5 and `BACKLOG.md`
SIMUL8-16.

## 6. Failure Modes & Recovery

| Failure | Behaviour |
|---|---|
| Control plane unreachable | The family service keeps serving its last-known scenario; a run record is written locally and pushed on reconnect |
| Simulator disabled | 503 `simulator_disabled`; no success is invented |
| Scenario not found | 404 naming the simulator and the scenario; the interaction is not simulated |
| Protocol peer sends malformed bytes | The decoder refuses with the party's own error and records the interaction |
| Seeded world missing a row | The handler answers the party's own not-found error; it never fabricates an identity |
| TCP listener peer disconnects | The session ends; no partial record is kept |
| Database outage | Handlers fail closed with 503; the protocol listener keeps its in-memory state |

## 7. Invariants

1. A scenario is deterministic: the same inputs produce the same bytes.
2. A simulator answers only where it is enabled for the environment; an
   environment that has not configured the simulator (section 5.1) does not
   use it at all.
3. Every simulated response is marked simulated and recorded.
4. A simulator holds no production credential and never mints a real identity,
   token, or certificate.
5. `env_id` scopes every simulator, scenario, seed row, and run.
6. No consuming service's domain tables are written by a simulator.
7. The control plane never sits on a protocol request path.
8. No consuming service imports Simul8, calls its management API, or holds a
   compile-time dependency on it: simulators stand in at the outside party's
   address and protocol.
9. No `unsafe` code.

## 8. Testing Strategy

- **Unit**: each simulator's pure script against the protocol's own worked
  examples.
- **Integration**: each protocol endpoint driven through the real wire path
  against a live schema.
- **E2E**: the operator surface exercised UI-only through the browser and the
  BFF proxy.

## 9. Open Questions

- Whether the console app ships its own shell or rides Sentin8:Dash
  exclusively for the first release.
- How an environment's routing (hostname resolution for a provider API, a
  modem row's `tcp_addr`, an upstream ACME directory URL) is declared so a
  sandbox environment reaches the simulator and a production environment
  reaches the real party, without any service change.
- The remaining simulator catalogue (design of record section 2).
